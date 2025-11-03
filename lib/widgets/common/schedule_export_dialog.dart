import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/excel_export_service.dart';

class ScheduleExportDialog extends StatefulWidget {
  const ScheduleExportDialog({super.key});

  @override
  State<ScheduleExportDialog> createState() => _ScheduleExportDialogState();
}

class _ScheduleExportDialogState extends State<ScheduleExportDialog> {
  final ExcelExportService _exportService = ExcelExportService();
  bool _isExporting = false;
  
  DateTime? _startDate;
  DateTime? _endDate;
  // ตั้งค่าคงที่: แยก sheet ตามพนักงาน และรวมลายเซ็นเสมอ
  final bool _separateSheetsByMember = true;
  final bool _includeSignatures = true;

  @override
  void initState() {
    super.initState();
    // ตั้งค่า default เป็นวันนี้เพื่อกัน null และให้ export ทำงานได้ทันที
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStartDate ? _startDate ?? DateTime.now() : _endDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF2C5364),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _exportToExcel() async {
    if (_isExporting) return;

    setState(() {
      _isExporting = true;
    });

    try {
      final result = await _exportService.exportVehicleScheduleToExcel(
        startDate: _startDate,
        endDate: _endDate,
        separateSheetsByMember: _separateSheetsByMember,
        includeSignatures: _includeSignatures, // ใช้ตัวเลือกจาก UI
      );

      // ดึงข้อมูลจาก result
      final excelFile = result['excelFile'] as File;
      final signatureFiles = (result['signatureFiles'] as List).cast<File>();
      final totalRecords = result['totalRecords'] as int;
      final totalSignatures = result['totalSignatures'] as int;

      if (mounted) {
        // แสดง dialog แทน SnackBar
        final String message = _includeSignatures && totalSignatures > 0
            ? 'ส่งออกไฟล์สำเร็จ!\n\nไฟล์ Excel: 1 ไฟล์\nลายเซ็น: $totalSignatures ไฟล์\nข้อมูลทั้งหมด: $totalRecords รายการ'
            : 'ส่งออกไฟล์ Excel สำเร็จ!\n\nข้อมูลทั้งหมด: $totalRecords รายการ';

        // ปิด dialog ส่งออกก่อน
        Navigator.of(context).pop();

        // แสดง dialog แชร์ไฟล์
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF203A43),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: Colors.green,
                  size: 28,
                ),
                const SizedBox(width: 12),
                const Text(
                  'ส่งออกสำเร็จ',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.blue.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue[300], size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'ไฟล์ถูกบันทึกไว้แล้ว\nคุณสามารถแชร์ไฟล์ได้ทันที',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'ปิด',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  try {
                    // แชร์ทั้งไฟล์ Excel และลายเซ็น (ถ้ามี)
                    final allFiles = [XFile(excelFile.path)];
                    if (_includeSignatures && signatureFiles.isNotEmpty) {
                      for (final file in signatureFiles) {
                        allFiles.add(XFile(file.path));
                      }
                    }
                    
                    final shareText = _includeSignatures && totalSignatures > 0
                        ? 'ตารางการเดินรถพร้อมลายเซ็น ($totalRecords รายการ)'
                        : 'ตารางการเดินรถ ($totalRecords รายการ)';
                    
                    await Share.shareXFiles(allFiles, text: shareText);
                    
                    // ปิด dialog หลังแชร์
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  } catch (e) {
                    print('Error sharing files: $e');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('❌ เกิดข้อผิดพลาดในการแชร์: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.share),
                label: const Text('แชร์ไฟล์'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF203A43),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      title: Row(
        children: [
          Icon(
            Icons.file_download,
            color: Colors.orange,
            size: 28,
          ),
          const SizedBox(width: 12),
          const Text(
            'ส่งออกข้อมูล Excel',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'กรอกเงื่อนไขการส่งออกข้อมูล (เว้นว่างเพื่อส่งออกทั้งหมด)',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),

            // ช่วงวันที่
            const Text(
              'ช่วงวันที่',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _selectDate(context, true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            color: Colors.white70,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _startDate != null
                                ? '${_startDate!.day}/${_startDate!.month}/${_startDate!.year}'
                                : 'วันที่เริ่มต้น',
                            style: TextStyle(
                              color: _startDate != null ? Colors.white : Colors.white54,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'ถึง',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _selectDate(context, false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            color: Colors.white70,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _endDate != null
                                ? '${_endDate!.day}/${_endDate!.month}/${_endDate!.year}'
                                : 'วันที่สิ้นสุด',
                            style: TextStyle(
                              color: _endDate != null ? Colors.white : Colors.white54,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // แสดงข้อมูลรูปแบบการส่งออก (ค่าคงที่)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.blue.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[300], size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'รูปแบบการส่งออก',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '• แยก Sheet ตามรหัสพนักงาน\n• รวมไฟล์ลายเซ็นเป็น PNG',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
          child: Text(
            'ยกเลิก',
            style: TextStyle(
              color: _isExporting ? Colors.grey : Colors.white70,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _isExporting ? null : _exportToExcel,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: _isExporting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : const Text('ส่งออก Excel'),
        ),
      ],
    );
  }
}