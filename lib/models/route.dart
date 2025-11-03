import 'package:cloud_firestore/cloud_firestore.dart';

class Route {
  final String msCode;     // รหัสเส้นทาง
  final String msName;     // ชื่อเส้นทาง
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Route({
    required this.msCode,
    required this.msName,
    this.createdAt,
    this.updatedAt,
  });

  // Factory constructor สำหรับสร้างจาก JSON (API Response)
  factory Route.fromJson(Map<String, dynamic> json) {
    return Route(
      msCode: json['ms_code'] as String,
      msName: json['ms_name'] as String,
    );
  }

  // Factory constructor สำหรับสร้างจาก Firestore Document
  factory Route.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Route(
      msCode: data['ms_code'] as String,
      msName: data['ms_name'] as String,
      createdAt: data['created_at'] != null 
          ? (data['created_at'] as Timestamp).toDate()
          : null,
      updatedAt: data['updated_at'] != null 
          ? (data['updated_at'] as Timestamp).toDate()
          : null,
    );
  }

  // แปลงเป็น Map สำหรับบันทึกใน Firestore
  Map<String, dynamic> toFirestore() {
    final now = Timestamp.now();
    return {
      'ms_code': msCode,
      'ms_name': msName,
      'created_at': createdAt != null ? Timestamp.fromDate(createdAt!) : now,
      'updated_at': now,
    };
  }

  // แปลงเป็น Map สำหรับ JSON
  Map<String, dynamic> toJson() {
    return {
      'ms_code': msCode,
      'ms_name': msName,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'Route(msCode: $msCode, msName: $msName)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Route &&
        other.msCode == msCode &&
        other.msName == msName;
  }

  @override
  int get hashCode => msCode.hashCode ^ msName.hashCode;

  // Copy with method
  Route copyWith({
    String? msCode,
    String? msName,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Route(
      msCode: msCode ?? this.msCode,
      msName: msName ?? this.msName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}