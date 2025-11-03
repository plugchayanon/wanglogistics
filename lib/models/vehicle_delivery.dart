import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum VehicleDeliveryType {
  pickup,   // รับรถ
  returnVehicle,   // ส่งรถ
}

extension VehicleDeliveryTypeExtension on VehicleDeliveryType {
  String get typeDisplayName {
    switch (this) {
      case VehicleDeliveryType.pickup:
        return 'รับรถ';
      case VehicleDeliveryType.returnVehicle:
        return 'ส่งรถ';
    }
  }
  
  String get typeAction {
    switch (this) {
      case VehicleDeliveryType.pickup:
        return 'การรับรถ';
      case VehicleDeliveryType.returnVehicle:
        return 'การส่งรถ';
    }
  }
  
  IconData get typeIcon {
    switch (this) {
      case VehicleDeliveryType.pickup:
        return Icons.login;
      case VehicleDeliveryType.returnVehicle:
        return Icons.logout;
    }
  }
  
  Color get typeColor {
    switch (this) {
      case VehicleDeliveryType.pickup:
        return Colors.green;
      case VehicleDeliveryType.returnVehicle:
        return Colors.orange;
    }
  }
}

class VehicleDelivery {
  final String id;
  final String memberId;
  final String vehicleId;
  final String vehicleLicensePlate;
  final int vehicleMileage; // เลขไมค์รถ (ตัวเลข)
  final VehicleDeliveryType type;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final String? imageUrl; // รูปภาพประกอบ
  final String? notes;
  final DateTime createdAt;

  VehicleDelivery({
    required this.id,
    required this.memberId,
    required this.vehicleId,
    required this.vehicleLicensePlate,
    required this.vehicleMileage,
    required this.type,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.imageUrl,
    this.notes,
    required this.createdAt,
  });

  factory VehicleDelivery.fromMap(Map<String, dynamic> map, String id) {
    return VehicleDelivery(
      id: id,
      memberId: map['memberId'] ?? '',
      vehicleId: map['vehicleId'] ?? '',
      vehicleLicensePlate: map['vehicleLicensePlate'] ?? '',
      vehicleMileage: map['vehicleMileage'] ?? 0,
      type: VehicleDeliveryType.values.firstWhere(
        (e) => e.toString() == map['type'],
        orElse: () => VehicleDeliveryType.pickup,
      ),
      timestamp: _parseTimestamp(map['timestamp']),
      latitude: map['latitude']?.toDouble() ?? 0.0,
      longitude: map['longitude']?.toDouble() ?? 0.0,
      imageUrl: map['imageUrl'],
      notes: map['notes'],
      createdAt: _parseTimestamp(map['createdAt']),
    );
  }

  static DateTime _parseTimestamp(dynamic timestamp) {
    if (timestamp == null) {
      return DateTime.now();
    }
    if (timestamp is Timestamp) {
      return timestamp.toDate();
    }
    if (timestamp is String) {
      try {
        return DateTime.parse(timestamp);
      } catch (e) {
        return DateTime.now();
      }
    }
    return DateTime.now();
  }

  Map<String, dynamic> toMap() {
    return {
      'memberId': memberId,
      'vehicleId': vehicleId,
      'vehicleLicensePlate': vehicleLicensePlate,
      'vehicleMileage': vehicleMileage,
      'type': type.toString(),
      'timestamp': Timestamp.fromDate(timestamp),
      'latitude': latitude,
      'longitude': longitude,
      'imageUrl': imageUrl,
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  String get typeDisplayName {
    switch (type) {
      case VehicleDeliveryType.pickup:
        return 'รับรถ';
      case VehicleDeliveryType.returnVehicle:
        return 'ส่งรถ';
    }
  }

  String get formattedTime {
    return '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
  }

  String get formattedDate {
    return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
  }
}