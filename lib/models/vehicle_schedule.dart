import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum VehicleScheduleType {
  startWork,
  endWork,
}

extension VehicleScheduleTypeExtension on VehicleScheduleType {
  String get typeDisplayName {
    switch (this) {
      case VehicleScheduleType.startWork:
        return 'เริ่มงาน';
      case VehicleScheduleType.endWork:
        return 'ส่งงาน';
    }
  }

  String get typeIcon {
    switch (this) {
      case VehicleScheduleType.startWork:
        return '🚀';
      case VehicleScheduleType.endWork:
        return '🏁';
    }
  }

  Color get typeColor {
    switch (this) {
      case VehicleScheduleType.startWork:
        return const Color(0xFF4CAF50); // Green
      case VehicleScheduleType.endWork:
        return const Color(0xFF2196F3); // Blue
    }
  }
}

class VehicleSchedule {
  final String id;
  final String memberId;
  final String vehicleId;
  final String routeId;
  final VehicleScheduleType type;
  final int mileage;
  final double latitude;
  final double longitude;
  final DateTime timestamp;
  final String? notes;

  VehicleSchedule({
    required this.id,
    required this.memberId,
    required this.vehicleId,
    required this.routeId,
    required this.type,
    required this.mileage,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.notes,
  });

  factory VehicleSchedule.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    
    return VehicleSchedule(
      id: doc.id,
      memberId: data['memberId'] ?? '',
      vehicleId: data['vehicleId'] ?? '',
      routeId: data['routeId'] ?? '',
      type: VehicleScheduleType.values.firstWhere(
        (e) => e.toString() == data['type'],
        orElse: () => VehicleScheduleType.startWork,
      ),
      mileage: data['mileage'] ?? 0,
      latitude: (data['latitude'] ?? 0.0).toDouble(),
      longitude: (data['longitude'] ?? 0.0).toDouble(),
      timestamp: (data['timestamp'] as Timestamp).toDate(),
      notes: data['notes'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'memberId': memberId,
      'vehicleId': vehicleId,
      'routeId': routeId,
      'type': type.toString(),
      'mileage': mileage,
      'latitude': latitude,
      'longitude': longitude,
      'timestamp': Timestamp.fromDate(timestamp),
      'notes': notes,
    };
  }

  @override
  String toString() {
    return 'VehicleSchedule(id: $id, memberId: $memberId, vehicleId: $vehicleId, routeId: $routeId, type: $type, mileage: $mileage, timestamp: $timestamp)';
  }
}