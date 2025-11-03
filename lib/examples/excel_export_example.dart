// ตัวอย่างการใช้งาน Excel Export Service พร้อมลายเซ็น
// วางไฟล์นี้ในหน้าจอที่ต้องการส่งออก Excel

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/excel_export_service.dart';

class ExcelExportExample {
  final ExcelExportService _excelService = ExcelExportService();

  // ตัวอย่างการใช้งานแบบใหม่ที่รวมลายเซ็น
  Future<void> exportScheduleWithSignatures({
    required BuildContext context,
    DateTime? startDate,
    DateTime? endDate,
    String? vehicleLicense,
    String? memberId,
    bool separateSheetsByMember = true,
  }) async {
    try {
      // แสดง Loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Text('กำลังส่งออกข้อมูล...'),
            ],
          ),
        ),
      );

      // ส่งออกข้อมูล (รวมลายเซ็น)
      final exportResult = await _excelService.exportVehicleScheduleToExcel(
        startDate: startDate,
        endDate: endDate,
        vehicleLicense: vehicleLicense,
        memberId: memberId,
        separateSheetsByMember: separateSheetsByMember,
        includeSignatures: true, // เปิดใช้งานการบันทึกลายเซ็น
      );

      // ปิด Loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // ดึงข้อมูลผลลัพธ์
      final excelFile = exportResult['excelFile'] as File;
      final signatureFiles = exportResult['signatureFiles'] as List<File>;
      final totalRecords = exportResult['totalRecords'] as int;
      final totalSignatures = exportResult['totalSignatures'] as int;

      // แสดงผลลัพธ์
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('ส่งออกสำเร็จ!'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ข้อมูลทั้งหมด: $totalRecords รายการ'),
                Text('ลายเซ็น: $totalSignatures ไฟล์'),
                const SizedBox(height: 10),
                Text('ไฟล์ Excel: ${excelFile.path}'),
                if (signatureFiles.isNotEmpty)
                  Text('ไฟล์ลายเซ็น: ${signatureFiles.length} ไฟล์'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('ตกลง'),
              ),
              ElevatedButton(
                onPressed: () => _shareFiles([excelFile, ...signatureFiles]),
                child: const Text('แชร์ไฟล์'),
              ),
            ],
          ),
        );
      }

    } catch (e) {
      // ปิด Loading dialog ถ้ายังเปิดอยู่
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // แสดง Error dialog
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('เกิดข้อผิดพลาด'),
            content: Text('ไม่สามารถส่งออกข้อมูลได้: $e'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('ตกลง'),
              ),
            ],
          ),
        );
      }
    }
  }

  // ตัวอย่างการใช้งานแบบเก่า (เฉพาะไฟล์ Excel)
  Future<void> exportScheduleExcelOnly({
    required BuildContext context,
    DateTime? startDate,
    DateTime? endDate,
    String? vehicleLicense,
    String? memberId,
    bool separateSheetsByMember = true,
  }) async {
    try {
      // แสดง Loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 20),
              Text('กำลังส่งออกข้อมูล...'),
            ],
          ),
        ),
      );

      // ส่งออกข้อมูล (ไม่รวมลายเซ็น)
      final exportResult = await _excelService.exportVehicleScheduleToExcel(
        startDate: startDate,
        endDate: endDate,
        vehicleLicense: vehicleLicense,
        memberId: memberId,
        separateSheetsByMember: separateSheetsByMember,
        includeSignatures: false, // ปิดการบันทึกลายเซ็น
      );

      // ปิด Loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      final excelFile = exportResult['excelFile'] as File;
      
      // แชร์ไฟล์ Excel
      await _shareFiles([excelFile]);

    } catch (e) {
      // ปิด Loading dialog ถ้ายังเปิดอยู่
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      // แสดง Error dialog
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('เกิดข้อผิดพลาด'),
            content: Text('ไม่สามารถส่งออกข้อมูลได้: $e'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('ตกลง'),
              ),
            ],
          ),
        );
      }
    }
  }

  // แชร์ไฟล์
  Future<void> _shareFiles(List<File> files) async {
    try {
      final xFiles = files.map((file) => XFile(file.path)).toList();
      await Share.shareXFiles(
        xFiles,
        text: 'ตารางการเดินรถและลายเซ็น',
      );
    } catch (e) {
      print('Error sharing files: $e');
    }
  }
}

// ตัวอย่าง Widget ปุ่มส่งออก
class ExcelExportButton extends StatelessWidget {
  final String? memberId;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? vehicleLicense;
  final bool includeSignatures;

  const ExcelExportButton({
    super.key,
    this.memberId,
    this.startDate,
    this.endDate,
    this.vehicleLicense,
    this.includeSignatures = true,
  });

  @override
  Widget build(BuildContext context) {
    final exporter = ExcelExportExample();

    return ElevatedButton.icon(
      onPressed: () {
        if (includeSignatures) {
          exporter.exportScheduleWithSignatures(
            context: context,
            startDate: startDate,
            endDate: endDate,
            vehicleLicense: vehicleLicense,
            memberId: memberId,
          );
        } else {
          exporter.exportScheduleExcelOnly(
            context: context,
            startDate: startDate,
            endDate: endDate,
            vehicleLicense: vehicleLicense,
            memberId: memberId,
          );
        }
      },
      icon: const Icon(Icons.download),
      label: Text(includeSignatures ? 'ส่งออก Excel + ลายเซ็น' : 'ส่งออก Excel'),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
    );
  }
}