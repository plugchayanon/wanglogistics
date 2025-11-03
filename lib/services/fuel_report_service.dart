import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/fuel_report.dart';

class FuelReportService {
  static const String _collectionPath = 'Logistics';
  static const String _fuelConsumptionDoc = 'Fuel Consumption';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ดึงข้อมูลรายงานการใช้น้ำมันทั้งหมด
  Future<List<VehicleFuelSummary>> getAllFuelReports() async {
    try {
      print('FuelReportService: Loading all fuel reports...');

      // ดึงข้อมูลจากโครงสร้าง: Logistics > Fuel Consumption > {vehicleLicense} > {dateKey}
      final mainDoc = await _firestore
          .collection(_collectionPath)
          .doc(_fuelConsumptionDoc)
          .get();
      
      print('FuelReportService: Main document exists: ${mainDoc.exists}');
      
      if (!mainDoc.exists) {
        print('FuelReportService: Main Fuel Consumption document does not exist');
        return [];
      }

      // ดึงรายชื่อ subcollections (ทะเบียนรถ)
      final List<FuelReport> allReports = [];
      
      // เนื่องจาก Firestore ไม่สามารถ list subcollections ได้โดยตรงจาก client
      // เราจะใช้วิธีการดึงข้อมูลทั้งหมดจาก collection groups
      final QuerySnapshot allRecords = await _firestore
          .collectionGroup('Fuel Consumption')  // หา collection ชื่อ Fuel Consumption ทุกตัว
          .get();

      print('FuelReportService: Found ${allRecords.docs.length} total records');

      // แต่เนื่องจากเราใช้ collection group อาจจะได้ข้อมูลผิด ให้ใช้วิธีอื่น
      // ลองดึงข้อมูลจากรถที่มีข้อมูลอยู่แล้ว (hard-coded vehicle IDs for now)
      final List<String> knownVehicles = await _getKnownVehicleIds();
      
      for (final vehicleId in knownVehicles) {
        try {
          final QuerySnapshot vehicleRecords = await _firestore
              .collection(_collectionPath)
              .doc(_fuelConsumptionDoc)
              .collection(vehicleId)
              .get();
          
          print('FuelReportService: Found ${vehicleRecords.docs.length} records for vehicle $vehicleId');
          
          for (final doc in vehicleRecords.docs) {
            try {
              final recordData = doc.data() as Map<String, dynamic>;
              print('FuelReportService: Processing record for vehicle $vehicleId: ${doc.id}');
              
              // แปลงข้อมูลจาก FuelConsumption format เป็น FuelReport format
              final report = _convertFuelConsumptionToFuelReport(recordData, vehicleId);
              allReports.add(report);
            } catch (e) {
              print('FuelReportService: Error processing record ${doc.id}: $e');
              continue;
            }
          }
        } catch (e) {
          print('FuelReportService: Error fetching records for vehicle $vehicleId: $e');
          continue;
        }
      }

      return _processReportsToSummaries(allReports);
    } catch (e) {
      print('FuelReportService: Error loading fuel reports: $e');
      throw Exception('ไม่สามารถโหลดข้อมูลรายงานได้: $e');
    }
  }

  // ดึงรายชื่อรถที่มีข้อมูลน้ำมัน (ในอนาคตอาจจะเก็บใน metadata)
  Future<List<String>> _getKnownVehicleIds() async {
    try {
      final Set<String> vehicleIds = {};
      
      // วิธีชั่วคราว: ลองดึงข้อมูลจาก collection อื่นที่มีข้อมูลรถ
      // หรือ hard-code รถที่รู้ว่ามีข้อมูล
      
      // ลองดูจาก Vehicle collection ถ้ามี
      try {
        final vehicleSnapshot = await _firestore
            .collection('Logistics')
            .doc('Vehicle')
            .get();
            
        if (vehicleSnapshot.exists) {
          final data = vehicleSnapshot.data();
          if (data != null && data['Records'] != null) {
            final List<dynamic> vehicleRecords = data['Records'];
            
            for (final record in vehicleRecords) {
              if (record is Map<String, dynamic> && record['vehicleLicense'] != null) {
                vehicleIds.add(record['vehicleLicense'].toString());
              }
            }
            
            print('FuelReportService: Found vehicle IDs from Vehicle collection: $vehicleIds');
            if (vehicleIds.isNotEmpty) {
              return vehicleIds.toList();
            }
          }
        }
      } catch (e) {
        print('FuelReportService: Could not fetch vehicle IDs from Vehicle collection: $e');
      }
      
      // ถ้าไม่พบ ให้ลองใช้ collection group query เพื่อหารถที่มีข้อมูล
      try {
        // ใช้ collectionGroup เพื่อหาข้อมูลจาก subcollection ทุกตัว
        // ตรวจสอบโครงสร้าง collection
        // await _firestore
        //     .collection(_collectionPath)
        //     .doc(_fuelConsumptionDoc)
        //     .limit(1)
        //     .get();
            
        print('FuelReportService: Checked collection structure');
        
        // หากไม่ได้ผล ลองหารถจากการลองชื่อที่รู้จัก
        final List<String> commonVehicleIds = ['1234', 'กก-1234', 'กก-5678', 'กก 1234', 'กก 5678'];
        
        for (final vehicleId in commonVehicleIds) {
          try {
            final QuerySnapshot testSnapshot = await _firestore
                .collection(_collectionPath)
                .doc(_fuelConsumptionDoc)
                .collection(vehicleId)
                .limit(1)
                .get();
                
            if (testSnapshot.docs.isNotEmpty) {
              vehicleIds.add(vehicleId);
              print('FuelReportService: Found data for vehicle: $vehicleId');
            }
          } catch (e) {
            // ไม่มีข้อมูลสำหรับรถนี้
          }
        }
        
        print('FuelReportService: Found vehicles with data: $vehicleIds');
        return vehicleIds.toList();
      } catch (e) {
        print('FuelReportService: Error checking for vehicle data: $e');
        return [];
      }
    } catch (e) {
      print('FuelReportService: Error in _getKnownVehicleIds: $e');
      return [];
    }
  }

  // แปลงข้อมูลจาก FuelConsumption format เป็น FuelReport format
  FuelReport _convertFuelConsumptionToFuelReport(Map<String, dynamic> data, String vehicleId) {
    return FuelReport(
      vehicleId: vehicleId,
      date: _extractDateFromTimestamp(data['recordedAt']),
      mileageReading: (data['mileageReading'] ?? 0).toDouble(),
      fuelAmount: (data['fuelAmount'] ?? 0).toDouble(),
      fuelPrice: (data['fuelPrice'] ?? 0).toDouble(),
      totalCost: (data['totalCost'] ?? 0).toDouble(),
      mileageImageUrl: data['mileageImageUrl'] ?? '',
      fuelImageUrl: data['fuelImageUrl'] ?? data['pumpNumberImageUrl'] ?? '', // ใช้ pumpNumberImageUrl ถ้าไม่มี fuelImageUrl
      pumpNumberImageUrl: data['pumpNumberImageUrl'],
      receiptImageUrl: data['receiptImageUrl'],
      carImageUrl: data['carImageUrl'],
      userId: data['userId'] ?? '',
      timestamp: data['recordedAt'] is Timestamp 
          ? (data['recordedAt'] as Timestamp).toDate()
          : DateTime.tryParse(data['recordedAt'].toString()) ?? DateTime.now(),
      notes: data['notes'],
      latitude: data['latitude']?.toDouble(),
      longitude: data['longitude']?.toDouble(),
      locationAddress: data['locationAddress'],
    );
  }

  // แปลง timestamp เป็น date string format ที่ใช้ในระบบ
  String _extractDateFromTimestamp(dynamic timestamp) {
    DateTime dateTime;
    
    if (timestamp is Timestamp) {
      dateTime = timestamp.toDate();
    } else if (timestamp is String) {
      dateTime = DateTime.tryParse(timestamp) ?? DateTime.now();
    } else {
      dateTime = DateTime.now();
    }
    
    // แปลงเป็น format dd/MM/yy (พ.ศ.)
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = (dateTime.year + 543).toString().substring(2); // แปลงเป็น พ.ศ. 2 หลัก
    
    return '$day/$month/$year';
  }

  List<VehicleFuelSummary> _processReportsToSummaries(List<FuelReport> allReports) {
    // จัดกลุ่มข้อมูลตามรถ
    final Map<String, List<FuelReport>> vehicleReports = {};

    for (final report in allReports) {
      if (!vehicleReports.containsKey(report.vehicleId)) {
        vehicleReports[report.vehicleId] = [];
      }
      vehicleReports[report.vehicleId]!.add(report);
    }

    // สร้าง VehicleFuelSummary สำหรับแต่ละรถ
    final List<VehicleFuelSummary> summaries = [];

    for (final vehicleEntry in vehicleReports.entries) {
      final vehicleId = vehicleEntry.key;
      final reports = vehicleEntry.value;

      // เรียงลำดับตามวันที่ (ใหม่ไปเก่า)
      reports.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      // สร้าง daily summaries
      final dailySummaries = _createDailySummaries(reports);

      summaries.add(VehicleFuelSummary(
        vehicleId: vehicleId,
        dailySummaries: dailySummaries,
      ));
    }

    // เรียงลำดับตามรถ
    summaries.sort((a, b) => a.vehicleId.compareTo(b.vehicleId));

    print('FuelReportService: Loaded ${summaries.length} vehicle summaries');
    return summaries;
  }

  // ดึงข้อมูลรายงานของรถคันเดียว
  Future<VehicleFuelSummary?> getVehicleFuelReport(String vehicleId) async {
    try {
      print('FuelReportService: Loading fuel report for vehicle: $vehicleId');

      final allSummaries = await getAllFuelReports();
      return allSummaries.firstWhere(
        (summary) => summary.vehicleId == vehicleId,
        orElse: () => VehicleFuelSummary(vehicleId: vehicleId, dailySummaries: []),
      );
    } catch (e) {
      print('FuelReportService: Error loading fuel report for vehicle $vehicleId: $e');
      throw Exception('ไม่สามารถโหลดข้อมูลรายงานของรถ $vehicleId ได้: $e');
    }
  }

  // สร้างสรุปรายวันจากรายการบันทึก
  List<DayFuelSummary> _createDailySummaries(List<FuelReport> reports) {
    // จัดกลุ่มตามวันที่
    final Map<String, List<FuelReport>> dailyReports = {};

    for (final report in reports) {
      final dateKey = report.date; // ใช้ date string จาก report โดยตรง

      if (!dailyReports.containsKey(dateKey)) {
        dailyReports[dateKey] = [];
      }
      dailyReports[dateKey]!.add(report);
    }

    // สร้าง DayFuelSummary สำหรับแต่ละวัน
    final List<DayFuelSummary> summaries = [];

    for (final entry in dailyReports.entries) {
      final date = entry.key;
      final dayReports = entry.value;

      // เรียงลำดับตามเวลาในแต่ละวัน
      dayReports.sort((a, b) => a.timestamp.compareTo(b.timestamp));

      // คำนวณค่าต่างๆ
      final currentMileage = _getCurrentMileage(dayReports);
      final previousMileage = _getPreviousMileage(dayReports);
      final totalFuel = _getTotalFuelAmount(dayReports);

      summaries.add(DayFuelSummary(
        date: date,
        currentMileage: currentMileage,
        previousMileage: previousMileage,
        fuelAmount: totalFuel,
        records: dayReports,
      ));
    }

    // เรียงลำดับตามวันที่ (ใหม่ไปเก่า)
    summaries.sort((a, b) {
      // แปลงวันที่จาก format "dd/MM/yy" เป็น DateTime เพื่อเปรียบเทียบ
      final dateA = _parseThaiDate(a.date);
      final dateB = _parseThaiDate(b.date);
      return dateB.compareTo(dateA);
    });

    return summaries;
  }

  double _getCurrentMileage(List<FuelReport> reports) {
    if (reports.isEmpty) return 0.0;
    
    // หาเลขไมค์สูงสุดในวันนั้น
    double maxMileage = reports.first.mileageReading;
    for (final report in reports) {
      if (report.mileageReading > maxMileage) {
        maxMileage = report.mileageReading;
      }
    }
    return maxMileage;
  }

  double _getPreviousMileage(List<FuelReport> reports) {
    if (reports.isEmpty) return 0.0;
    
    // หาเลขไมค์ต่ำสุดในวันนั้น
    double minMileage = reports.first.mileageReading;
    for (final report in reports) {
      if (report.mileageReading < minMileage) {
        minMileage = report.mileageReading;
      }
    }
    return minMileage;
  }

  double _getTotalFuelAmount(List<FuelReport> reports) {
    if (reports.isEmpty) return 0.0;
    
    double total = 0.0;
    for (final report in reports) {
      total += report.fuelAmount;
    }
    return total;
  }

  DateTime _parseThaiDate(String dateStr) {
    try {
      // แยกส่วนประกอบของวันที่ (format: dd/MM/yy)
      final parts = dateStr.split('/');
      if (parts.length != 3) {
        return DateTime.now(); // fallback
      }

      final day = int.parse(parts[0]);
      final month = int.parse(parts[1]);
      final year = int.parse(parts[2]) + 2000; // แปลง yy เป็น yyyy

      // แปลงจาก พ.ศ. เป็น ค.ศ. (ลบ 543)
      final gregorianYear = year > 2500 ? year - 543 : year;

      return DateTime(gregorianYear, month, day);
    } catch (e) {
      print('Error parsing date: $dateStr, error: $e');
      return DateTime.now(); // fallback
    }
  }

  // บันทึกรายงานการใช้น้ำมัน
  Future<void> saveFuelReport(FuelReport report) async {
    try {
      print('FuelReportService: Saving fuel report for vehicle: ${report.vehicleId}');

      final docRef = _firestore
          .collection(_collectionPath)
          .doc(_fuelConsumptionDoc);

      // ใช้ transaction เพื่อเพิ่มข้อมูลใน array
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);

        if (!snapshot.exists) {
          // สร้าง document ใหม่ถ้ายังไม่มี
          transaction.set(docRef, {
            'Records': [_reportToMap(report)],
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          // เพิ่มข้อมูลใน array ที่มีอยู่
          transaction.update(docRef, {
            'Records': FieldValue.arrayUnion([_reportToMap(report)]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

      print('FuelReportService: Fuel report saved successfully');
    } catch (e) {
      print('FuelReportService: Error saving fuel report: $e');
      throw Exception('ไม่สามารถบันทึกรายงานการใช้น้ำมันได้: $e');
    }
  }

  Map<String, dynamic> _reportToMap(FuelReport report) {
    return {
      'vehicleLicense': report.vehicleId,
      'date': report.date,
      'mileageReading': report.mileageReading,
      'fuelAmount': report.fuelAmount,
      'fuelPrice': report.fuelPrice,
      'totalCost': report.totalCost,
      'mileageImageUrl': report.mileageImageUrl,
      'fuelImageUrl': report.fuelImageUrl,
      'pumpNumberImageUrl': report.pumpNumberImageUrl,
      'receiptImageUrl': report.receiptImageUrl,
      'carImageUrl': report.carImageUrl,
      'userId': report.userId,
      'recordedAt': report.timestamp.toIso8601String(),
      'notes': report.notes,
      'latitude': report.latitude,
      'longitude': report.longitude,
      'locationAddress': report.locationAddress,
    };
  }
}