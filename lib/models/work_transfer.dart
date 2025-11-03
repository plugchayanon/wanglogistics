import 'package:cloud_firestore/cloud_firestore.dart';

class WorkTransfer {
  final String id;
  final String shipmentNo;
  final String fromUserId;
  final String fromUserName;
  final String toUserId;
  final String toUserName;
  final String memCode;
  final String memName;
  final String memAddress;
  final String routeCode;
  final String routeName;
  final String vehicleId;
  final String dataType; // 'goods' หรือ 'invoices'
  final String status; // 'pending', 'accepted', 'rejected'
  final String originalDateKey; // วันที่ของข้อมูลเดิม
  final DateTime transferredAt;
  final DateTime? processedAt;
  final String? note;
  final Map<String, dynamic>? originalData; // ข้อมูลเดิมจาก pickup

  WorkTransfer({
    required this.id,
    required this.shipmentNo,
    required this.fromUserId,
    required this.fromUserName,
    required this.toUserId,
    required this.toUserName,
    required this.memCode,
    required this.memName,
    required this.memAddress,
    required this.routeCode,
    required this.routeName,
    required this.vehicleId,
    required this.dataType,
    required this.status,
    required this.originalDateKey,
    required this.transferredAt,
    this.processedAt,
    this.note,
    this.originalData,
  });

  // Create from JSON
  factory WorkTransfer.fromJson(Map<String, dynamic> json) {
    return WorkTransfer(
      id: json['id']?.toString() ?? '',
      shipmentNo: json['shipmentNo']?.toString() ?? '',
      fromUserId: json['fromUserId']?.toString() ?? '',
      fromUserName: json['fromUserName']?.toString() ?? '',
      toUserId: json['toUserId']?.toString() ?? '',
      toUserName: json['toUserName']?.toString() ?? '',
      memCode: json['memCode']?.toString() ?? '',
      memName: json['memName']?.toString() ?? '',
      memAddress: json['memAddress']?.toString() ?? '',
      routeCode: json['routeCode']?.toString() ?? '',
      routeName: json['routeName']?.toString() ?? '',
      vehicleId: json['vehicleId']?.toString() ?? '',
      dataType: json['dataType']?.toString() ?? 'goods',
      status: json['status']?.toString() ?? 'pending',
      originalDateKey: json['originalDateKey']?.toString() ?? '',
      transferredAt: json['transferredAt'] is Timestamp 
          ? (json['transferredAt'] as Timestamp).toDate()
          : DateTime.parse(json['transferredAt']?.toString() ?? DateTime.now().toIso8601String()),
      processedAt: json['processedAt'] != null
          ? (json['processedAt'] is Timestamp 
              ? (json['processedAt'] as Timestamp).toDate()
              : DateTime.parse(json['processedAt'].toString()))
          : null,
      note: json['note']?.toString(),
      originalData: json['originalData'] as Map<String, dynamic>?,
    );
  }

  // Create from Firestore document
  factory WorkTransfer.fromFirestore(Map<String, dynamic> data, String documentId) {
    return WorkTransfer(
      id: documentId,
      shipmentNo: data['shipmentNo']?.toString() ?? '',
      fromUserId: data['fromUserId']?.toString() ?? '',
      fromUserName: data['fromUserName']?.toString() ?? '',
      toUserId: data['toUserId']?.toString() ?? '',
      toUserName: data['toUserName']?.toString() ?? '',
      memCode: data['memCode']?.toString() ?? '',
      memName: data['memName']?.toString() ?? '',
      memAddress: data['memAddress']?.toString() ?? '',
      routeCode: data['routeCode']?.toString() ?? '',
      routeName: data['routeName']?.toString() ?? '',
      vehicleId: data['vehicleId']?.toString() ?? '',
      dataType: data['dataType']?.toString() ?? 'goods',
      status: data['status']?.toString() ?? 'pending',
      originalDateKey: data['originalDateKey']?.toString() ?? '',
      transferredAt: data['transferredAt'] is Timestamp 
          ? (data['transferredAt'] as Timestamp).toDate()
          : DateTime.now(),
      processedAt: data['processedAt'] != null
          ? (data['processedAt'] is Timestamp 
              ? (data['processedAt'] as Timestamp).toDate()
              : null)
          : null,
      note: data['note']?.toString(),
      originalData: data['originalData'] as Map<String, dynamic>?,
    );
  }

  // Convert to JSON for Firestore
  Map<String, dynamic> toFirestore() {
    return {
      'shipmentNo': shipmentNo,
      'fromUserId': fromUserId,
      'fromUserName': fromUserName,
      'toUserId': toUserId,
      'toUserName': toUserName,
      'memCode': memCode,
      'memName': memName,
      'memAddress': memAddress,
      'routeCode': routeCode,
      'routeName': routeName,
      'vehicleId': vehicleId,
      'dataType': dataType,
      'status': status,
      'originalDateKey': originalDateKey,
      'transferredAt': Timestamp.fromDate(transferredAt),
      'processedAt': processedAt != null ? Timestamp.fromDate(processedAt!) : null,
      'note': note,
      'originalData': originalData,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  // Copy with new values
  WorkTransfer copyWith({
    String? id,
    String? shipmentNo,
    String? fromUserId,
    String? fromUserName,
    String? toUserId,
    String? toUserName,
    String? memCode,
    String? memName,
    String? memAddress,
    String? routeCode,
    String? routeName,
    String? vehicleId,
    String? dataType,
    String? status,
    String? originalDateKey,
    DateTime? transferredAt,
    DateTime? processedAt,
    String? note,
    Map<String, dynamic>? originalData,
  }) {
    return WorkTransfer(
      id: id ?? this.id,
      shipmentNo: shipmentNo ?? this.shipmentNo,
      fromUserId: fromUserId ?? this.fromUserId,
      fromUserName: fromUserName ?? this.fromUserName,
      toUserId: toUserId ?? this.toUserId,
      toUserName: toUserName ?? this.toUserName,
      memCode: memCode ?? this.memCode,
      memName: memName ?? this.memName,
      memAddress: memAddress ?? this.memAddress,
      routeCode: routeCode ?? this.routeCode,
      routeName: routeName ?? this.routeName,
      vehicleId: vehicleId ?? this.vehicleId,
      dataType: dataType ?? this.dataType,
      status: status ?? this.status,
      originalDateKey: originalDateKey ?? this.originalDateKey,
      transferredAt: transferredAt ?? this.transferredAt,
      processedAt: processedAt ?? this.processedAt,
      note: note ?? this.note,
      originalData: originalData ?? this.originalData,
    );
  }

  @override
  String toString() {
    return 'WorkTransfer(id: $id, shipmentNo: $shipmentNo, from: $fromUserName, to: $toUserName, status: $status)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WorkTransfer && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}