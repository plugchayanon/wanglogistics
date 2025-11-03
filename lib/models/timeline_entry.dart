import 'package:cloud_firestore/cloud_firestore.dart';

enum TimelineStatus {
  pickup('pickup', 'รับพัสดุ', '📦'),
  shipping('shipping', 'กำลังจัดส่ง', '🚚'),
  delivered('delivered', 'ส่งสำเร็จ', '✅');

  const TimelineStatus(this.value, this.displayName, this.emoji);
  final String value;
  final String displayName;
  final String emoji;
}

class TimelineEntry {
  final String id;
  final String customerCode;
  final String customerName;
  final String employeeId;
  final TimelineStatus status;
  final DateTime timestamp;
  final int shipmentCount;
  final double? latitude;
  final double? longitude;
  final String? address;
  final String? note;
  final List<String>? photos; // รูปภาพที่บันทึก
  final String? signatureUrl; // URL ของลายเซ็น

  TimelineEntry({
    required this.id,
    required this.customerCode,
    required this.customerName,
    required this.employeeId,
    required this.status,
    required this.timestamp,
    required this.shipmentCount,
    this.latitude,
    this.longitude,
    this.address,
    this.note,
    this.photos,
    this.signatureUrl,
  });

  // Convert to Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'customerCode': customerCode,
      'customerName': customerName,
      'employeeId': employeeId,
      'status': status.value,
      'timestamp': Timestamp.fromDate(timestamp),
      'shipmentCount': shipmentCount,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'note': note,
      'photos': photos,
      'signatureUrl': signatureUrl,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  // Create from Firestore
  factory TimelineEntry.fromFirestore(String docId, Map<String, dynamic> data) {
    return TimelineEntry(
      id: docId,
      customerCode: data['customerCode'] ?? '',
      customerName: data['customerName'] ?? '',
      employeeId: data['employeeId'] ?? '',
      status: TimelineStatus.values.firstWhere(
        (s) => s.value == data['status'],
        orElse: () => TimelineStatus.pickup,
      ),
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      shipmentCount: data['shipmentCount'] ?? 0,
      latitude: data['latitude']?.toDouble(),
      longitude: data['longitude']?.toDouble(),
      address: data['address'],
      note: data['note'],
      photos: data['photos'] != null ? List<String>.from(data['photos']) : null,
      signatureUrl: data['signatureUrl'],
    );
  }

  TimelineEntry copyWith({
    String? id,
    String? customerCode,
    String? customerName,
    String? employeeId,
    TimelineStatus? status,
    DateTime? timestamp,
    int? shipmentCount,
    double? latitude,
    double? longitude,
    String? address,
    String? note,
    List<String>? photos,
    String? signatureUrl,
  }) {
    return TimelineEntry(
      id: id ?? this.id,
      customerCode: customerCode ?? this.customerCode,
      customerName: customerName ?? this.customerName,
      employeeId: employeeId ?? this.employeeId,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
      shipmentCount: shipmentCount ?? this.shipmentCount,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      note: note ?? this.note,
      photos: photos ?? this.photos,
      signatureUrl: signatureUrl ?? this.signatureUrl,
    );
  }

  // Helper for getting formatted date key
  String get dateKey {
    return '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}';
  }

  // Helper for status description
  String get statusDescription {
    switch (status) {
      case TimelineStatus.pickup:
        return 'รับพัสดุจากลูกค้า $customerName จำนวน $shipmentCount รายการ';
      case TimelineStatus.shipping:
        return 'เริ่มจัดส่งพัสดุให้ลูกค้า $customerName จำนวน $shipmentCount รายการ';
      case TimelineStatus.delivered:
        return 'จัดส่งพัสดุให้ลูกค้า $customerName สำเร็จ จำนวน $shipmentCount รายการ';
    }
  }

  // Helper for location display
  String get locationDisplay {
    if (address != null && address!.isNotEmpty) {
      return address!;
    }
    if (latitude != null && longitude != null) {
      return '${latitude!.toStringAsFixed(6)}, ${longitude!.toStringAsFixed(6)}';
    }
    return 'ไม่ระบุตำแหน่ง';
  }
}