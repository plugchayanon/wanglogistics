import 'package:geolocator/geolocator.dart';

class LocationService {
  static const String _tag = 'LocationService';

  /// ตรวจสอบและขอสิทธิ์ในการเข้าถึงตำแหน่ง
  static Future<bool> _handleLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    // ตรวจสอบว่าบริการตำแหน่งเปิดอยู่หรือไม่
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      print('$_tag: Location services are disabled.');
      return false;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        print('$_tag: Location permissions are denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      print('$_tag: Location permissions are permanently denied');
      return false;
    }

    return true;
  }

  /// รับตำแหน่งปัจจุบันของผู้ใช้
  static Future<Position?> getCurrentLocation() async {
    try {
      print('$_tag: Requesting location permission...');
      
      // ตรวจสอบสิทธิ์
      final hasPermission = await _handleLocationPermission();
      if (!hasPermission) {
        print('$_tag: Location permission denied');
        return null;
      }

      print('$_tag: Getting current position...');
      
      // รับตำแหน่งปัจจุบัน
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10), // หมดเวลา 10 วินาที
      );

      print('$_tag: Location found - Lat: ${position.latitude}, Lng: ${position.longitude}');
      return position;
    } catch (e) {
      print('$_tag: Error getting location: $e');
      return null;
    }
  }

  /// แปลงตำแหน่ง GPS เป็นที่อยู่ (รองรับในอนาคต)
  static Future<String?> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      // ใช้ placemarks เพื่อแปลงพิกัดเป็นที่อยู่
      // ต้องติดตั้ง geocoding package แยกต่างหาก
      // final placemarks = await placemarkFromCoordinates(latitude, longitude);
      
      // สำหรับตอนนี้จะคืนค่าพิกัดแทน
      return 'Lat: ${latitude.toStringAsFixed(6)}, Lng: ${longitude.toStringAsFixed(6)}';
    } catch (e) {
      print('$_tag: Error getting address: $e');
      return null;
    }
  }

  /// ตรวจสอบว่าบริการตำแหน่งพร้อมใช้งานหรือไม่
  static Future<bool> isLocationServiceAvailable() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      final permission = await Geolocator.checkPermission();
      
      return serviceEnabled && 
             permission != LocationPermission.denied && 
             permission != LocationPermission.deniedForever;
    } catch (e) {
      print('$_tag: Error checking location service: $e');
      return false;
    }
  }

  /// รับตำแหน่งพร้อมข้อมูลที่อยู่
  static Future<LocationData?> getCurrentLocationWithAddress() async {
    try {
      final position = await getCurrentLocation();
      if (position == null) return null;

      final address = await getAddressFromCoordinates(
        position.latitude,
        position.longitude,
      );

      return LocationData(
        latitude: position.latitude,
        longitude: position.longitude,
        address: address ?? 'ไม่สามารถระบุที่อยู่ได้',
        accuracy: position.accuracy,
        timestamp: DateTime.now(),
      );
    } catch (e) {
      print('$_tag: Error getting location with address: $e');
      return null;
    }
  }
}

/// คลาสสำหรับเก็บข้อมูลตำแหน่ง
class LocationData {
  final double latitude;
  final double longitude;
  final String address;
  final double accuracy;
  final DateTime timestamp;

  LocationData({
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.accuracy,
    required this.timestamp,
  });

  @override
  String toString() {
    return 'LocationData(lat: $latitude, lng: $longitude, address: $address, accuracy: ${accuracy.toStringAsFixed(1)}m)';
  }

  /// แปลงเป็น Map สำหรับบันทึกใน Firestore
  Map<String, dynamic> toMap() {
    return {
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'accuracy': accuracy,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// สร้างจาก Map
  factory LocationData.fromMap(Map<String, dynamic> map) {
    return LocationData(
      latitude: map['latitude']?.toDouble() ?? 0.0,
      longitude: map['longitude']?.toDouble() ?? 0.0,
      address: map['address'] ?? '',
      accuracy: map['accuracy']?.toDouble() ?? 0.0,
      timestamp: DateTime.parse(map['timestamp'] ?? DateTime.now().toIso8601String()),
    );
  }
}