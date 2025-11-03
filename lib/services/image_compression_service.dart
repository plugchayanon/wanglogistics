import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

/// Service สำหรับบีบอัดรูปภาพเพื่อลดขนาดและเพิ่มความเร็วในการ upload
/// 
/// Features:
/// - บีบอัดรูปภาพสำหรับการแสดงผล (คุณภาพปานกลาง)
/// - บีบอัดรูปภาพสำหรับ upload (คุณภาพต่ำกว่า แต่ upload เร็ว)
/// - บีบอัดลายเซ็น (Uint8List)
/// - ตรวจสอบว่าต้องการบีบอัดหรือไม่
/// - ล้างไฟล์ temp ที่บีบอัดไว้
class ImageCompressionService {
  /// บีบอัดรูปภาพสำหรับการแสดงผล (คุณภาพปานกลาง)
  /// 
  /// เหมาะสำหรับแสดงใน list หรือ preview
  /// - คุณภาพ: 70%
  /// - ขนาดสูงสุด: 1024x1024 px
  /// - ลดขนาดได้ประมาณ 60-80%
  static Future<File?> compressForDisplay(File file) async {
    try {
      print('🖼️ Compressing image for display: ${file.path}');
      
      final dir = await getTemporaryDirectory();
      final targetPath = path.join(
        dir.path,
        'compressed_display_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      
      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        quality: 70,        // คุณภาพ 70% (ดูชัดเจนพอ)
        minWidth: 1024,     // ความกว้างสูงสุด 1024px
        minHeight: 1024,    // ความสูงสูงสุด 1024px
        format: CompressFormat.jpeg,
      );
      
      if (result != null) {
        final originalSize = await file.length();
        final compressedSize = await result.length();
        final reduction = ((1 - compressedSize / originalSize) * 100).toStringAsFixed(1);
        
        print('✅ Display compression success:');
        print('   Original: ${(originalSize / 1024 / 1024).toStringAsFixed(2)} MB');
        print('   Compressed: ${(compressedSize / 1024 / 1024).toStringAsFixed(2)} MB');
        print('   Reduction: $reduction%');
        
        return File(result.path);
      }
      
      print('⚠️ Compression returned null, using original');
      return file;
      
    } catch (e) {
      print('❌ Error compressing image for display: $e');
      return file; // ถ้า compress ไม่สำเร็จ ใช้รูปต้นฉบับ
    }
  }
  
  /// บีบอัดรูปภาพสำหรับ Upload (คุณภาพต่ำกว่า แต่ upload เร็ว)
  /// 
  /// เหมาะสำหรับส่งไปเก็บใน Firebase Storage หรือ API
  /// - คุณภาพ: 60%
  /// - ขนาดสูงสุด: 800x800 px
  /// - ลดขนาดได้ประมาณ 80-90%
  /// - ลดเวลา upload ได้ประมาณ 70-80%
  static Future<File?> compressForUpload(File file) async {
    try {
      print('📤 Compressing image for upload: ${file.path}');
      
      final dir = await getTemporaryDirectory();
      final targetPath = path.join(
        dir.path,
        'compressed_upload_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      
      final result = await FlutterImageCompress.compressAndGetFile(
        file.absolute.path,
        targetPath,
        quality: 60,        // คุณภาพ 60% (ลดขนาดมากขึ้น)
        minWidth: 800,      // ความกว้างสูงสุด 800px
        minHeight: 800,     // ความสูงสูงสุด 800px
        format: CompressFormat.jpeg,
      );
      
      if (result != null) {
        final originalSize = await file.length();
        final compressedSize = await result.length();
        final reduction = ((1 - compressedSize / originalSize) * 100).toStringAsFixed(1);
        final timeSaved = (originalSize - compressedSize) / (1024 * 1024) * 2; // ประมาณ 2 วินาทีต่อ MB
        
        print('✅ Upload compression success:');
        print('   Original: ${(originalSize / 1024 / 1024).toStringAsFixed(2)} MB');
        print('   Compressed: ${(compressedSize / 1024 / 1024).toStringAsFixed(2)} MB');
        print('   Reduction: $reduction%');
        print('   ⚡ Estimated time saved: ${timeSaved.toStringAsFixed(1)} seconds');
        
        return File(result.path);
      }
      
      print('⚠️ Compression returned null, using original');
      return file;
      
    } catch (e) {
      print('❌ Error compressing image for upload: $e');
      return file;
    }
  }
  
  /// บีบอัดรูปภาพสำหรับ Upload แบบหลายรูปพร้อมกัน (Batch)
  /// 
  /// ใช้สำหรับบีบอัดรูปหลายรูปพร้อมกัน เพื่อประหยัดเวลา
  static Future<List<File>> compressMultipleForUpload(List<File> files) async {
    try {
      print('📦 Batch compressing ${files.length} images...');
      
      final compressedFiles = <File>[];
      var totalOriginalSize = 0;
      var totalCompressedSize = 0;
      
      for (int i = 0; i < files.length; i++) {
        final file = files[i];
        final originalSize = await file.length();
        totalOriginalSize += originalSize;
        
        print('📸 Compressing image ${i + 1}/${files.length}...');
        
        final compressedFile = await compressForUpload(file);
        if (compressedFile != null) {
          compressedFiles.add(compressedFile);
          final compressedSize = await compressedFile.length();
          totalCompressedSize += compressedSize;
        } else {
          compressedFiles.add(file);
          totalOriginalSize += originalSize;
        }
      }
      
      final totalReduction = ((1 - totalCompressedSize / totalOriginalSize) * 100).toStringAsFixed(1);
      print('✅ Batch compression complete:');
      print('   Total original: ${(totalOriginalSize / 1024 / 1024).toStringAsFixed(2)} MB');
      print('   Total compressed: ${(totalCompressedSize / 1024 / 1024).toStringAsFixed(2)} MB');
      print('   Total reduction: $totalReduction%');
      
      return compressedFiles;
      
    } catch (e) {
      print('❌ Error in batch compression: $e');
      return files;
    }
  }
  
  /// บีบอัด Uint8List (สำหรับลายเซ็น)
  /// 
  /// ใช้สำหรับบีบอัดลายเซ็นที่เป็น byte array
  /// - คุณภาพ: 85% (คุณภาพสูงหน่อยสำหรับลายเซ็น)
  /// - ขนาดสูงสุด: 600x400 px
  static Future<Uint8List?> compressBytes(
    Uint8List data, {
    int quality = 85,
    int minWidth = 600,
    int minHeight = 400,
  }) async {
    try {
      print('🖊️ Compressing signature data...');
      
      final result = await FlutterImageCompress.compressWithList(
        data,
        quality: quality,
        minWidth: minWidth,
        minHeight: minHeight,
        format: CompressFormat.png, // ลายเซ็นใช้ PNG เพื่อความคมชัด
      );
      
      final reduction = ((1 - result.length / data.length) * 100).toStringAsFixed(1);
      print('✅ Signature compressed:');
      print('   Original: ${(data.length / 1024).toStringAsFixed(0)} KB');
      print('   Compressed: ${(result.length / 1024).toStringAsFixed(0)} KB');
      print('   Reduction: $reduction%');
      
      return result;
      
    } catch (e) {
      print('❌ Error compressing signature: $e');
      return data;
    }
  }
  
  /// ตรวจสอบว่ารูปภาพต้องการ compress หรือไม่
  /// 
  /// ตรวจสอบขนาดไฟล์ว่าเกินค่าที่กำหนดหรือไม่
  /// - Default: 1 MB (1024 KB)
  static Future<bool> needsCompression(File file, {int maxSizeKB = 1024}) async {
    try {
      final size = await file.length();
      final sizeKB = size / 1024;
      final needs = sizeKB > maxSizeKB;
      
      if (needs) {
        print('⚠️ File needs compression: ${sizeKB.toStringAsFixed(0)} KB > $maxSizeKB KB');
      } else {
        print('✅ File size OK: ${sizeKB.toStringAsFixed(0)} KB <= $maxSizeKB KB');
      }
      
      return needs;
    } catch (e) {
      print('❌ Error checking file size: $e');
      return false;
    }
  }
  
  /// ล้างไฟล์ temp ที่ compress ไว้
  /// 
  /// ควรเรียกใช้หลังจาก upload สำเร็จแล้ว เพื่อประหยัด storage
  static Future<void> clearTempCompressedFiles() async {
    try {
      print('🗑️ Clearing temporary compressed files...');
      
      final dir = await getTemporaryDirectory();
      final files = dir.listSync();
      
      var deletedCount = 0;
      var freedSpace = 0;
      
      for (final file in files) {
        if (file is File && 
            (file.path.contains('compressed_display_') || 
             file.path.contains('compressed_upload_'))) {
          try {
            final size = await file.length();
            await file.delete();
            deletedCount++;
            freedSpace += size;
          } catch (e) {
            print('⚠️ Could not delete temp file: ${file.path}');
          }
        }
      }
      
      if (deletedCount > 0) {
        print('✅ Cleared $deletedCount temporary compressed files');
        print('   Freed space: ${(freedSpace / 1024 / 1024).toStringAsFixed(2)} MB');
      } else {
        print('ℹ️ No temporary files to clear');
      }
      
    } catch (e) {
      print('❌ Error clearing temp files: $e');
    }
  }
  
  /// ตรวจสอบขนาดไฟล์และแสดงข้อมูล
  static Future<Map<String, dynamic>> getFileInfo(File file) async {
    try {
      final size = await file.length();
      final sizeMB = size / 1024 / 1024;
      final sizeKB = size / 1024;
      
      return {
        'path': file.path,
        'size_bytes': size,
        'size_kb': sizeKB,
        'size_mb': sizeMB,
        'formatted': sizeMB >= 1 
            ? '${sizeMB.toStringAsFixed(2)} MB'
            : '${sizeKB.toStringAsFixed(0)} KB',
      };
    } catch (e) {
      print('❌ Error getting file info: $e');
      return {
        'path': file.path,
        'error': e.toString(),
      };
    }
  }
  
  /// เปรียบเทียบขนาดไฟล์ก่อนและหลัง compression
  static Future<Map<String, dynamic>> compareFiles(File original, File compressed) async {
    try {
      final originalSize = await original.length();
      final compressedSize = await compressed.length();
      final reduction = ((1 - compressedSize / originalSize) * 100);
      final savedSize = originalSize - compressedSize;
      
      return {
        'original_size_mb': originalSize / 1024 / 1024,
        'compressed_size_mb': compressedSize / 1024 / 1024,
        'reduction_percentage': reduction,
        'saved_size_mb': savedSize / 1024 / 1024,
        'formatted_original': '${(originalSize / 1024 / 1024).toStringAsFixed(2)} MB',
        'formatted_compressed': '${(compressedSize / 1024 / 1024).toStringAsFixed(2)} MB',
        'formatted_reduction': '${reduction.toStringAsFixed(1)}%',
      };
    } catch (e) {
      print('❌ Error comparing files: $e');
      return {'error': e.toString()};
    }
  }
}
