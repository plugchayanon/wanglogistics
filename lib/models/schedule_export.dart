class ScheduleExport {
  final String id;
  final String memberId;
  final String memberName;
  final String vehicleId;
  final String vehicleLicense;
  final String route;
  final String workType;
  final int? startWorkMileage;
  final int? endWorkMileage;
  final Map<String, double>? startWorkLocation;
  final Map<String, double>? endWorkLocation;
  final DateTime? startWorkTimestamp;
  final DateTime? endWorkTimestamp;
  final String? startWorkRecordedAt;
  final String? endWorkRecordedAt;
  final String? accommodation;
  final String? photoSubmission;
  final String? signature;
  final DateTime? lastUpdated;
  final DateTime date;

  ScheduleExport({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.vehicleId,
    required this.vehicleLicense,
    required this.route,
    required this.workType,
    this.startWorkMileage,
    this.endWorkMileage,
    this.startWorkLocation,
    this.endWorkLocation,
    this.startWorkTimestamp,
    this.endWorkTimestamp,
    this.startWorkRecordedAt,
    this.endWorkRecordedAt,
    this.accommodation,
    this.photoSubmission,
    this.signature,
    this.lastUpdated,
    required this.date,
  });

  factory ScheduleExport.fromFirestore(Map<String, dynamic> data, String docId, DateTime date) {
    return ScheduleExport(
      id: docId,
      memberId: data['memberId'] ?? '',
      memberName: data['memberName'] ?? '',
      vehicleId: data['vehicleId'] ?? '',
      vehicleLicense: data['vehicleLicense'] ?? '',
      route: data['route'] ?? '',
      workType: data['workType'] ?? '',
      startWorkMileage: data['startWorkMileage']?.toInt(),
      endWorkMileage: data['endWorkMileage']?.toInt(),
      startWorkLocation: data['startWorkLocation'] != null 
          ? Map<String, double>.from(data['startWorkLocation']) 
          : null,
      endWorkLocation: data['endWorkLocation'] != null 
          ? Map<String, double>.from(data['endWorkLocation']) 
          : null,
      startWorkTimestamp: data['startWorkTimestamp']?.toDate(),
      endWorkTimestamp: data['endWorkTimestamp']?.toDate(),
      startWorkRecordedAt: data['startWorkRecordedAt'],
      endWorkRecordedAt: data['endWorkRecordedAt'],
      accommodation: data['accommodation'],
      photoSubmission: data['photoSubmission'],
      signature: data['signature'],
      lastUpdated: data['lastUpdated']?.toDate(),
      date: date,
    );
  }

  // คำนวณระยะทางที่วิ่ง
  int? get totalDistance {
    if (startWorkMileage != null && endWorkMileage != null) {
      return endWorkMileage! - startWorkMileage!;
    }
    return null;
  }

  // คำนวณเวลาทำงาน
  Duration? get workDuration {
    if (startWorkTimestamp != null && endWorkTimestamp != null) {
      return endWorkTimestamp!.difference(startWorkTimestamp!);
    }
    return null;
  }

  // แปลงเป็น Map สำหรับ Excel
  Map<String, dynamic> toExcelRow() {
    return {
      'วันที่': '${date.day}/${date.month}/${date.year}',
      'รหัสพนักงาน': memberId,
      'ชื่อพนักงาน': memberName,
      'ทะเบียนรถ': vehicleLicense,
      'เส้นทาง': route,
      'ประเภทงาน': workType == 'startWork' ? 'เริ่มงาน' : 'ส่งงาน',
      'เลขไมล์เริ่มงาน': startWorkMileage,
      'เลขไมล์ส่งงาน': endWorkMileage,
      'ระยะทางรวม': totalDistance,
      'เวลาเริ่มงาน': startWorkTimestamp != null 
          ? '${startWorkTimestamp!.hour.toString().padLeft(2, '0')}:${startWorkTimestamp!.minute.toString().padLeft(2, '0')}' 
          : '',
      'เวลาส่งงาน': endWorkTimestamp != null 
          ? '${endWorkTimestamp!.hour.toString().padLeft(2, '0')}:${endWorkTimestamp!.minute.toString().padLeft(2, '0')}' 
          : '',
      'ชั่วโมงทำงาน': workDuration != null 
          ? '${workDuration!.inHours}:${(workDuration!.inMinutes % 60).toString().padLeft(2, '0')}' 
          : '',
      'ที่พัก': accommodation ?? '',
      'การถ่ายรูป': photoSubmission ?? '',
      'GPS เริ่มงาน': startWorkLocation != null 
          ? '${startWorkLocation!['latitude']}, ${startWorkLocation!['longitude']}' 
          : '',
      'GPS ส่งงาน': endWorkLocation != null 
          ? '${endWorkLocation!['latitude']}, ${endWorkLocation!['longitude']}' 
          : '',
    };
  }
}