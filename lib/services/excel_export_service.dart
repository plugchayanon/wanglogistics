import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class ExcelExportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ส่งออกข้อมูลตารางการเดินรถเป็น Excel
  Future<Map<String, dynamic>> exportVehicleScheduleToExcel({
    DateTime? startDate,
    DateTime? endDate,
    String? vehicleLicense,
    String? memberId,
    bool separateSheetsByMember = true, // เพิ่ม option สำหรับแยก sheet
    bool includeSignatures = true, // เพิ่ม option สำหรับรวมลายเซ็น
  }) async {
    try {
      print('ExcelExportService: Starting Excel export...');
      
      // สร้าง Excel workbook
      final excel = Excel.createExcel();
      
      // ลบ sheet default
      excel.delete('Sheet1');
      
      // ดึงข้อมูลจาก Firestore
      final scheduleData = await _fetchScheduleData(
        startDate: startDate,
        endDate: endDate,
        vehicleLicense: vehicleLicense,
        memberId: memberId,
      );
      
      print('ExcelExportService: Found ${scheduleData.length} records');
      
      if (separateSheetsByMember && memberId == null) {
        // แยก sheet ตามรหัสพนักงาน
        await _createSeparateSheetsByMember(excel, scheduleData);
      } else {
        // สร้าง sheet เดียวรวมทุกคน
        await _createSingleSheet(excel, scheduleData, memberId);
      }
      
      // บันทึกไฟล์ Excel
      final directory = await getApplicationDocumentsDirectory();
      final fileName = separateSheetsByMember && memberId == null
          ? 'ตารางการเดินรถ_แยกพนักงาน_${DateTime.now().millisecondsSinceEpoch}.xlsx'
          : 'ตารางการเดินรถ_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final excelFile = File('${directory.path}/$fileName');
      
      final excelBytes = excel.encode();
      if (excelBytes != null) {
        await excelFile.writeAsBytes(excelBytes);
        print('ExcelExportService: Excel file saved: ${excelFile.path}');
      } else {
        throw Exception('Failed to encode Excel file');
      }
      
      // บันทึกลายเซ็นเป็นไฟล์แยก (ถ้าเลือกไว้)
      List<File> signatureFiles = [];
      if (includeSignatures) {
        signatureFiles = await _saveSignaturesAsSeparateFiles(scheduleData);
        print('ExcelExportService: Saved ${signatureFiles.length} signature files');
      }
      
      // ส่งคืนข้อมูลทั้งไฟล์ Excel และไฟล์ลายเซ็น
      return {
        'excelFile': excelFile,
        'signatureFiles': signatureFiles,
        'totalRecords': scheduleData.length,
        'totalSignatures': signatureFiles.length,
      };
      
    } catch (e) {
      print('ExcelExportService: Error exporting to Excel: $e');
      throw Exception('Failed to export Excel file: $e');
    }
  }

  // สร้าง sheet แยกตามรหัสพนักงาน
  Future<void> _createSeparateSheetsByMember(Excel excel, List<Map<String, dynamic>> allData) async {
    // จัดกลุ่มข้อมูลตามรหัสพนักงาน
    final Map<String, List<Map<String, dynamic>>> groupedData = {};
    
    for (final data in allData) {
      final memberId = data['memberId'] as String? ?? 'ไม่ระบุ';
      if (!groupedData.containsKey(memberId)) {
        groupedData[memberId] = [];
      }
      groupedData[memberId]!.add(data);
    }
    
    // สร้าง sheet summary รวม
    _createSummarySheet(excel, groupedData);
    
    // สร้าง sheet สำหรับแต่ละพนักงาน
    for (final entry in groupedData.entries) {
      final memberId = entry.key;
      final memberData = entry.value;
      
      // จำกัดชื่อ sheet ไม่เกิน 31 ตัวอักษร (ข้อจำกัดของ Excel)
      String sheetName = 'พนง_$memberId';
      if (sheetName.length > 31) {
        sheetName = sheetName.substring(0, 31);
      }
      
      final sheet = excel[sheetName];
      
      // สร้างหัวตาราง
      _createHeaders(sheet, isIndividualSheet: true, memberId: memberId);
      
      // เพิ่มข้อมูล
      await _addDataToSheet(sheet, memberData, startRow: 3); // เริ่มที่แถว 3 เพราะมี header พิเศษ
    }
  }

  // สร้าง sheet เดียวรวมทุกคน
  Future<void> _createSingleSheet(Excel excel, List<Map<String, dynamic>> allData, String? memberId) async {
    final sheetName = memberId != null ? 'พนักงาน_$memberId' : 'ตารางการเดินรถ';
    final sheet = excel[sheetName];
    
    // สร้างหัวตาราง
    _createHeaders(sheet, isIndividualSheet: false);
    
    // เพิ่มข้อมูล
    await _addDataToSheet(sheet, allData, startRow: 1);
  }

  // สร้าง sheet สรุปรวม
  void _createSummarySheet(Excel excel, Map<String, List<Map<String, dynamic>>> groupedData) {
    final sheet = excel['สรุปรวม'];
    
    // หัวตาราง summary
    final summaryHeaders = [
      'รหัสพนักงาน',
      'จำนวนวันทำงาน',
      'ระยะทางรวม (กม.)',
      'เฉลี่ยระยะทางต่อวัน (กม.)',
      'รถที่ใช้บ่อยที่สุด',
      'เส้นทางที่ใช้บ่อยที่สุด',
    ];
    
    // ใส่หัวตาราง
    for (int i = 0; i < summaryHeaders.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
      cell.value = TextCellValue(summaryHeaders[i]);
      cell.cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#2E7D32'),
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      );
    }
    
    // คำนวณและใส่ข้อมูลสรุป
    int rowIndex = 1;
    for (final entry in groupedData.entries) {
      final memberId = entry.key;
      final memberData = entry.value;
      
      // คำนวณสถิติ
      final workDays = memberData.length;
      final totalDistance = _calculateTotalDistance(memberData);
      final avgDistance = workDays > 0 ? (totalDistance / workDays).toStringAsFixed(1) : '0';
      final mostUsedVehicle = _getMostUsedVehicle(memberData);
      final mostUsedRoute = _getMostUsedRoute(memberData);
      
      final summaryRowData = [
        memberId,
        workDays.toString(),
        totalDistance.toStringAsFixed(1),
        avgDistance,
        mostUsedVehicle,
        mostUsedRoute,
      ];
      
      for (int i = 0; i < summaryRowData.length; i++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex));
        cell.value = TextCellValue(summaryRowData[i]);
        
        // สลับสีแถว
        if (rowIndex % 2 == 0) {
          cell.cellStyle = CellStyle(backgroundColorHex: ExcelColor.fromHexString('#F1F8E9'));
        }
      }
      rowIndex++;
    }
    
    // ปรับขนาดคอลัมน์
    for (int i = 0; i < summaryHeaders.length; i++) {
      sheet.setColumnAutoFit(i);
    }
  }

  // สร้างหัวตาราง
  void _createHeaders(Sheet sheet, {bool isIndividualSheet = false, String? memberId}) {
    int startRow = 0;
    
    // ถ้าเป็น sheet ของพนักงานคนเดียว ใส่ข้อมูลพนักงานก่อน
    if (isIndividualSheet && memberId != null) {
      final titleCell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0));
      titleCell.value = TextCellValue('ข้อมูลการทำงาน - พนักงาน: $memberId');
      titleCell.cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#1976D2'),
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      );
      
      // Merge cells สำหรับหัวเรื่อง
      sheet.merge(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
                  CellIndex.indexByColumnRow(columnIndex: 11, rowIndex: 0));
      
      startRow = 2;
    }
    
    // หัวตารางตามที่ผู้ใช้ต้องการ (12 คอลัมน์)
    final headers = [
      'วันที่',
      'รหัสพนักงาน',
      'เส้นทาง',
      'ทะเบียนรถ',
      'เลขไมล์เริ่มงาน',
      'เวลาเริ่มงาน',
      'เลขไมล์จบงาน',
      'เวลาจบงาน',
      'ระยะทาง (กม.)',
      'ถ่ายรูปไหม',
      'พักที่พักไหม',
      'ลายเซ็น',
    ];
    
    // ใส่หัวตาราง
    for (int i = 0; i < headers.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: startRow));
      cell.value = TextCellValue(headers[i]);
      cell.cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#4CAF50'),
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      );
    }
  }

  // เพิ่มข้อมูลลง sheet
  Future<void> _addDataToSheet(Sheet sheet, List<Map<String, dynamic>> data, {int startRow = 1}) async {
    int rowIndex = startRow;
    for (final record in data) {
      final String dateKey = (record['dateKey'] ?? '').toString();
      final String memberId = (record['memberId'] ?? '').toString();
      final String route = (record['route'] ?? '').toString();
      final String vehicle = (record['vehicleLicense'] ?? record['vehicleId'] ?? '').toString();
      final String startMileage = (record['startWorkMileage']?.toString() ?? '');
      final String startTime = _formatTimestamp(record['startWorkTimestamp'] ?? record['startWorkRecordedAt']);
      final String endMileage = (record['endWorkMileage']?.toString() ?? '');
      final String endTime = _formatTimestamp(record['endWorkTimestamp'] ?? record['endWorkRecordedAt']);
      final String distance = _calculateDistance(record);
      final String tookPhotos = _toYesNo(record['photoSubmission']);
      final String hasAccommodation = _toYesNo(record['accommodation']);
      final String hasSignature = _hasSignature(record['signatureImageData'] ?? record['signature']) ? 'ใช่' : 'ไม่';

      final rowData = [
        dateKey,
        memberId,
        route,
        vehicle,
        startMileage,
        startTime,
        endMileage,
        endTime,
        distance,
        tookPhotos,
        hasAccommodation,
        hasSignature,
      ];

      for (int i = 0; i < rowData.length; i++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: rowIndex));
        cell.value = TextCellValue(rowData[i]);
        if (rowIndex % 2 == 0) {
          cell.cellStyle = CellStyle(backgroundColorHex: ExcelColor.fromHexString('#F5F5F5'));
        }
      }

      rowIndex++;
    }
    // ปรับขนาดคอลัมน์ (12 คอลัมน์)
    for (int i = 0; i < 12; i++) {
      sheet.setColumnAutoFit(i);
    }
  }

  // ดึงหมายเลขครั้งที่จาก sessionId (เลิกใช้งานสำหรับรูปแบบหัวตารางใหม่)
  // String _getSessionNumber(Map<String, dynamic> record) { ... }

  // คำนวณระยะทางรวม
  double _calculateTotalDistance(List<Map<String, dynamic>> data) {
    double total = 0;
    for (final record in data) {
      // ใช้ totalMileage ที่คำนวณไว้แล้วใน session
      final totalMileage = record['totalMileage'] as num?;
      if (totalMileage != null) {
        total += totalMileage.toDouble();
      } else {
        // fallback สำหรับข้อมูลเก่า
        final startMileage = record['startWorkMileage'] as int?;
        final endMileage = record['endWorkMileage'] as int?;
        if (startMileage != null && endMileage != null) {
          total += (endMileage - startMileage);
        }
      }
    }
    return total;
  }

  // หารถที่ใช้บ่อยที่สุด
  String _getMostUsedVehicle(List<Map<String, dynamic>> data) {
    final Map<String, int> vehicleCount = {};
    for (final record in data) {
      final vehicle = record['vehicleLicense'] as String? ?? '';
      vehicleCount[vehicle] = (vehicleCount[vehicle] ?? 0) + 1;
    }
    
    if (vehicleCount.isEmpty) return 'ไม่ระบุ';
    
    return vehicleCount.entries
        .reduce((a, b) => a.value > b.value ? a : b)
        .key;
  }

  // หาเส้นทางที่ใช้บ่อยที่สุด
  String _getMostUsedRoute(List<Map<String, dynamic>> data) {
    final Map<String, int> routeCount = {};
    for (final record in data) {
      final route = record['route'] as String? ?? '';
      routeCount[route] = (routeCount[route] ?? 0) + 1;
    }
    
    if (routeCount.isEmpty) return 'ไม่ระบุ';
    
    return routeCount.entries
        .reduce((a, b) => a.value > b.value ? a : b)
        .key;
  }

  // คำนวณระยะทาง
  String _calculateDistance(Map<String, dynamic> data) {
    // ใช้ totalMileage ที่คำนวณไว้แล้วใน session
    final totalMileage = data['totalMileage'] as num?;
    if (totalMileage != null) {
      return totalMileage.toString();
    }
    
    // fallback สำหรับข้อมูลเก่า
    final startMileage = data['startWorkMileage'] as int?;
    final endMileage = data['endWorkMileage'] as int?;
    
    if (startMileage != null && endMileage != null) {
      return '${endMileage - startMileage}';
    }
    return '0';
  }

  // คำนวณชั่วโมงทำงาน (เลิกใช้งานสำหรับรูปแบบหัวตารางใหม่)
  // String _calculateWorkHours(Map<String, dynamic> data) { ... }

  // ดึงข้อมูลตารางการเดินรถจาก Firestore (รองรับ workSessions array)
  Future<List<Map<String, dynamic>>> _fetchScheduleData({
    DateTime? startDate,
    DateTime? endDate,
    String? vehicleLicense,
    String? memberId,
  }) async {
    final List<Map<String, dynamic>> allData = [];
    
    try {
      print('ExcelExportService: Fetching schedule data (prefix-based docIds)...');
      // Normalize dates (default to today if null) and ensure from <= to
      final now = DateTime.now();
      DateTime from = DateTime((startDate ?? now).year, (startDate ?? now).month, (startDate ?? now).day);
      DateTime to = DateTime((endDate ?? now).year, (endDate ?? now).month, (endDate ?? now).day);
      if (from.isAfter(to)) {
        final tmp = from; from = to; to = tmp;
      }

      // Resolve employee IDs (from 'members' collection or provided memberId)
      final scheduleDoc = _firestore.collection('Logistics').doc('schedule');
      final List<String> employeeIds = await _getEmployeeIds(memberId: memberId);
      print('ExcelExportService: Employees to scan: ${employeeIds.length}');

      // Iterate employees and date range, query by docId prefix yyyy-MM-dd_
      for (final empId in employeeIds) {
        DateTime cursor = from;
        while (!cursor.isAfter(to)) {
          final y = cursor.year.toString().padLeft(4, '0');
          final m = cursor.month.toString().padLeft(2, '0');
          final d = cursor.day.toString().padLeft(2, '0');
          final datePrefix = '$y-$m-$d' + '_';

          try {
            final qs = await scheduleDoc
                .collection(empId)
                .orderBy(FieldPath.documentId)
                .startAt([datePrefix])
                .endAt(['${datePrefix}\uf8ff'])
                .get();

            print('ExcelExportService: $empId $datePrefix -> ${qs.docs.length} docs');

            for (final doc in qs.docs) {
              final data = doc.data();
              // Optional vehicle filter (no-op if null)
              if (!_matchesVehicleFilter(data, vehicleLicense)) continue;

              final extractedDateKey = doc.id.split('_').first;
              final sessions = _extractWorkSessions(data, empId, extractedDateKey);
              allData.addAll(sessions);
            }
          } catch (e) {
            print('ExcelExportService: Query error emp=$empId, prefix=$datePrefix -> $e');
          }

          cursor = cursor.add(const Duration(days: 1));
        }
      }

      print('ExcelExportService: Total sessions found: ${allData.length}');
      
      // เรียงข้อมูลตามวันที่และเวลา
      allData.sort((a, b) {
        final dateA = a['dateKey'] as String? ?? '';
        final dateB = b['dateKey'] as String? ?? '';
        if (dateA != dateB) {
          return dateB.compareTo(dateA); // เรียงจากใหม่ไปเก่า
        }
        // ถ้าวันที่เดียวกัน เรียงตาม sessionId
        final sessionA = a['sessionId'] as String? ?? '';
        final sessionB = b['sessionId'] as String? ?? '';
        return sessionB.compareTo(sessionA);
      });
      
    } catch (e) {
      print('ExcelExportService: Error fetching schedule data: $e');
      print('ExcelExportService: Stack trace: ${StackTrace.current}');
    }
    
    return allData;
  }

  // ดึงรายชื่อพนักงานจาก Logistics/members/member
  Future<List<String>> _getEmployeeIds({String? memberId}) async {
    if (memberId != null && memberId.isNotEmpty) {
      return [memberId];
    }
    try {
      final snap = await _firestore
          .collection('Logistics')
          .doc('members')
          .collection('member')
          .get();
      // ใช้ field 'id' ถ้ามี ไม่มีก็ใช้ doc.id
      return snap.docs
          .map((d) => ((d.data()['id']) ?? d.id).toString().trim())
          .where((id) => id.isNotEmpty)
          .toList();
    } catch (e) {
      print('ExcelExportService: Error loading employees from Logistics/members/member: $e');
      return [];
    }
  }

  // แปลง workSessions array เป็น records แยกกัน
  List<Map<String, dynamic>> _extractWorkSessions(
    Map<String, dynamic> documentData,
    String memberId,
    String dateKey,
  ) {
    final List<Map<String, dynamic>> sessions = [];
    
    // workSessions เป็น List (รูปแบบหนึ่ง)
    if (documentData.containsKey('workSessions') && documentData['workSessions'] is List) {
      final workSessions = documentData['workSessions'] as List?;
      if (workSessions != null) {
        for (final session in workSessions) {
          if (session is Map<String, dynamic>) {
            final m = Map<String, dynamic>.from(session);
            m['memberId'] = memberId;
            m['dateKey'] = dateKey;
            sessions.add(m);
          }
        }
      }
      return sessions;
    }

    // sessionData เป็น Map เดี่ยว (อีกรูปแบบหนึ่ง)
    if (documentData.containsKey('sessionData') && documentData['sessionData'] is Map) {
      final m = Map<String, dynamic>.from(documentData['sessionData'] as Map);
      m['memberId'] = memberId;
      m['dateKey'] = dateKey;
      // เติม totalMileage ถ้ายังไม่มี
      if (m['totalMileage'] == null && m['startWorkMileage'] != null && m['endWorkMileage'] != null) {
        final start = m['startWorkMileage'];
        final end = m['endWorkMileage'];
        if (start is num && end is num) {
          m['totalMileage'] = (end - start);
        }
      }
      sessions.add(m);
      return sessions;
    }

    // โครงสร้างเก่า (flatten ทั้งเอกสาร)
    final legacySession = Map<String, dynamic>.from(documentData);
    legacySession['memberId'] = memberId;
    legacySession['dateKey'] = dateKey;
    sessions.add(legacySession);
    
    return sessions;
  }

  // ตรวจสอบว่าข้อมูลตรงกับเงื่อนไข vehicle filter หรือไม่
  bool _matchesVehicleFilter(
    Map<String, dynamic> data,
    String? vehicleLicense,
  ) {
    // ถ้าไม่มี filter ทะเบียนรถ ให้ผ่านทั้งหมด
    if (vehicleLicense == null || vehicleLicense.isEmpty) {
      return true;
    }
    
    // ตรวจสอบทะเบียนรถ
    bool vehicleMatches = false;
    
    // ตรวจสอบใน workSessions array
    if (data.containsKey('workSessions')) {
      final workSessions = data['workSessions'] as List?;
      if (workSessions != null) {
        for (final session in workSessions) {
          if (session is Map<String, dynamic>) {
            final sessionVehicle = session['vehicleLicense'] as String? ?? '';
            if (sessionVehicle.toLowerCase().contains(vehicleLicense.toLowerCase())) {
              vehicleMatches = true;
              break;
            }
          }
        }
      }
    } else {
      // ตรวจสอบในข้อมูลเก่า (backward compatibility)
      final dataVehicle = data['vehicleLicense'] as String? ?? '';
      vehicleMatches = dataVehicle.toLowerCase().contains(vehicleLicense.toLowerCase());
    }
    
    return vehicleMatches;
  }


  // แปลงประเภทงานให้อ่านง่าย (เลิกใช้งานสำหรับรูปแบบหัวตารางใหม่)
  // String _getWorkTypeDisplay(dynamic workType) { ... }

  // จัดรูปแบบ timestamp
  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return '';
    
    try {
      DateTime dateTime;
      
      if (timestamp is Timestamp) {
        dateTime = timestamp.toDate();
      } else if (timestamp is String) {
        dateTime = DateTime.parse(timestamp);
      } else {
        return timestamp.toString();
      }
      
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return timestamp.toString();
    }
  }

  // ตรวจสอบว่ามีลายเซ็นหรือไม่
  bool _hasSignature(dynamic signatureData) {
    if (signatureData == null) return false;
    if (signatureData is String && signatureData.isNotEmpty) return true;
    if (signatureData is Uint8List && signatureData.isNotEmpty) return true;
    return false;
  }

  // แปลงค่าเป็น ใช่/ไม่ สำหรับคอลัมน์ boolean-like
  String _toYesNo(dynamic v) {
    if (v == null) return 'ไม่';
    if (v is bool) return v ? 'ใช่' : 'ไม่';
    final s = v.toString().trim().toLowerCase();
    if (s.isEmpty || s == '0' || s == 'false' || s == 'null' || s == 'ไม่มี' || s == 'ไม่') return 'ไม่';
    return 'ใช่';
  }

  // เพิ่มลายเซ็นลงในเซลล์ Excel (เลิกใช้งานสำหรับรูปแบบหัวตารางใหม่)
  // Future<void> _addSignatureToCell(...) { ... }

  // ดาวน์โหลดลายเซ็นจาก URL
  Future<Uint8List?> _downloadSignatureFromUrl(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (e) {
      print('ExcelExportService: Error downloading signature from URL: $e');
    }
    return null;
  }

  // บันทึกลายเซ็นทั้งหมดเป็นไฟล์แยก
  Future<List<File>> _saveSignaturesAsSeparateFiles(List<Map<String, dynamic>> data) async {
    final List<File> signatureFiles = [];
    final directory = await getApplicationDocumentsDirectory();
    final signaturesDir = Directory('${directory.path}/signatures_${DateTime.now().millisecondsSinceEpoch}');
    await signaturesDir.create(recursive: true);
    
    for (int i = 0; i < data.length; i++) {
      final record = data[i];
      final signatureData = record['signatureImageData'] ?? record['signature'];
      
      if (signatureData != null) {
        try {
          Uint8List? imageBytes;
          
          if (signatureData is String && signatureData.isNotEmpty) {
            if (signatureData.startsWith('data:image')) {
              final base64String = signatureData.split(',').last;
              imageBytes = base64Decode(base64String);
            } else if (signatureData.startsWith('http')) {
              imageBytes = await _downloadSignatureFromUrl(signatureData);
            } else {
              imageBytes = base64Decode(signatureData);
            }
          } else if (signatureData is Uint8List) {
            imageBytes = signatureData;
          }
          
          if (imageBytes != null && imageBytes.isNotEmpty) {
            final fileName = 'signature_${record['memberId']}_${record['dateKey']}_${record['sessionId'] ?? i}.png';
            final signatureFile = File('${signaturesDir.path}/$fileName');
            await signatureFile.writeAsBytes(imageBytes);
            signatureFiles.add(signatureFile);
          }
        } catch (e) {
          print('ExcelExportService: Error saving signature $i: $e');
        }
      }
    }
    
    return signatureFiles;
  }
}