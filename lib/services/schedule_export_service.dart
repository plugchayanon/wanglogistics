import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import '../models/schedule_export.dart';

class ScheduleExportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ดึงข้อมูลตารางงานตามวันที่
  Future<List<ScheduleExport>> getSchedulesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final List<ScheduleExport> schedules = [];
      
      // วนลูปแต่ละวัน
      for (DateTime date = startDate; date.isBefore(endDate.add(Duration(days: 1))); date = date.add(Duration(days: 1))) {
        final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        
        // ดึงรายชื่อ member ทั้งหมดจาก collection members
        final membersSnapshot = await _firestore.collection('members').get();
        
        for (final memberDoc in membersSnapshot.docs) {
          try {
            final scheduleDoc = await _firestore
                .collection('Logistics')
                .doc('schedule')
                .collection(memberDoc.id)
                .doc(dateKey)
                .get();
                
            if (scheduleDoc.exists) {
              final data = scheduleDoc.data() as Map<String, dynamic>;
              // เพิ่มข้อมูล member
              data['memberId'] = memberDoc.id;
              data['memberName'] = memberDoc.data()['name'] ?? memberDoc.id;
              
              schedules.add(ScheduleExport.fromFirestore(data, scheduleDoc.id, date));
            }
          } catch (e) {
            print('Error fetching data for member ${memberDoc.id} on $dateKey: $e');
            continue;
          }
        }
      }
      
      return schedules;
    } catch (e) {
      print('Error fetching schedules: $e');
      throw Exception('ไม่สามารถดึงข้อมูลได้: $e');
    }
  }

  // สร้างไฟล์ Excel
  Future<String> createExcelFile(List<ScheduleExport> schedules, DateTime startDate, DateTime endDate) async {
    try {
      final excel = Excel.createExcel();
      final sheet = excel['ตารางการเดินรถ'];
      
      // ลบ sheet เริ่มต้น
      excel.delete('Sheet1');
      
      // เพิ่มหัวตาราง
      final headers = [
        'วันที่',
        'รหัสพนักงาน',
        'ชื่อพนักงาน',
        'ทะเบียนรถ',
        'เส้นทาง',
        'ประเภทงาน',
        'เลขไมล์เริ่มงาน',
        'เลขไมล์ส่งงาน',
        'ระยะทางรวม',
        'เวลาเริ่มงาน',
        'เวลาส่งงาน',
        'ชั่วโมงทำงาน',
        'ที่พัก',
        'การถ่ายรูป',
        'GPS เริ่มงาน',
        'GPS ส่งงาน',
      ];
      
      // เขียนหัวตาราง
      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = TextCellValue(headers[i]);
        // ตั้งค่าสไตล์สำหรับหัวตาราง
        cell.cellStyle = CellStyle(
          fontColorHex: ExcelColor.white,
          backgroundColorHex: ExcelColor.blue,
        );
      }
      
      // เขียนข้อมูล
      for (int i = 0; i < schedules.length; i++) {
        final rowData = schedules[i].toExcelRow();
        int colIndex = 0;
        
        for (final value in rowData.values) {
          final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: colIndex, rowIndex: i + 1));
          
          if (value is int) {
            cell.value = IntCellValue(value);
          } else if (value is double) {
            cell.value = DoubleCellValue(value);
          } else {
            cell.value = TextCellValue(value?.toString() ?? '');
          }
          
          colIndex++;
        }
      }
      
      // ปรับขนาดคอลัมน์อัตโนมัติ
      for (int i = 0; i < headers.length; i++) {
        sheet.setColumnAutoFit(i);
      }
      
      // บันทึกไฟล์
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'ตารางการเดินรถ_${startDate.day}-${startDate.month}-${startDate.year}_ถึง_${endDate.day}-${endDate.month}-${endDate.year}.xlsx';
      final filePath = '${directory.path}/$fileName';
      
      final file = File(filePath);
      await file.writeAsBytes(excel.encode()!);
      
      return filePath;
    } catch (e) {
      print('Error creating Excel file: $e');
      throw Exception('ไม่สามารถสร้างไฟล์ Excel ได้: $e');
    }
  }

  // แชร์ไฟล์ Excel
  Future<void> shareExcelFile(String filePath) async {
    try {
      final xFile = XFile(filePath);
      await Share.shareXFiles(
        [xFile],
        text: 'ตารางการเดินรถ',
        subject: 'ข้อมูลตารางการเดินรถ',
      );
    } catch (e) {
      print('Error sharing file: $e');
      throw Exception('ไม่สามารถแชร์ไฟล์ได้: $e');
    }
  }

  // Export และแชร์ในขั้นตอนเดียว
  Future<void> exportAndShare(DateTime startDate, DateTime endDate) async {
    try {
      // ดึงข้อมูล
      final schedules = await getSchedulesByDateRange(startDate, endDate);
      
      if (schedules.isEmpty) {
        throw Exception('ไม่พบข้อมูลในช่วงวันที่ที่เลือก');
      }
      
      // สร้างไฟล์ Excel
      final filePath = await createExcelFile(schedules, startDate, endDate);
      
      // แชร์ไฟล์
      await shareExcelFile(filePath);
      
    } catch (e) {
      print('Error in exportAndShare: $e');
      rethrow;
    }
  }
}