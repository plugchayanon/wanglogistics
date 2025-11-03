import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geolocator/geolocator.dart';
import '../models/vehicle_delivery.dart';
import '../models/member.dart';
import '../models/vehicle.dart';

class VehicleDeliveryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // สร้าง date key สำหรับจัดเก็บข้อมูล
  String _formatDateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  // ตรวจสอบรถที่สามารถใช้ระบบรับ-ส่งได้ (เฉพาะรถร่วมวังเภสัช)
  Future<List<Vehicle>> getAvailableVehicles() async {
    try {
      print('Loading available vehicles for delivery...');
      final querySnapshot = await _firestore
          .collection('vehicles')
          .where('vehicleType', isEqualTo: 'รถร่วมวังเภสัช')
          .where('isActive', isEqualTo: true)
          .get()
          .timeout(const Duration(seconds: 10));

      final vehicles = querySnapshot.docs
          .map((doc) => Vehicle.fromMap(doc.data(), doc.id))
          .toList();

      print('Found ${vehicles.length} available vehicles');
      return vehicles;
    } catch (e) {
      print('Error loading available vehicles: $e');
      throw Exception('ไม่สามารถโหลดข้อมูลรถได้: $e');
    }
  }

  // ดึงข้อมูลการรับ-ส่งรถของวันนี้
  Future<Map<String, VehicleDelivery?>> getTodayDelivery(String memberId, String licensePlate) async {
    try {
      print('Loading today delivery for member: $memberId, vehicle: $licensePlate');
      
      final now = DateTime.now();
      final dateKey = _formatDateKey(now);
      
      // ดึงข้อมูลจาก Logistics > delivery > ทะเบียนรถ > วันที่
      final deliveryDoc = await _firestore
          .collection('Logistics')
          .doc('delivery')
          .collection(licensePlate)
          .doc(dateKey)
          .get()
          .timeout(const Duration(seconds: 10));

      VehicleDelivery? pickup;
      VehicleDelivery? returnVehicle;

      if (deliveryDoc.exists) {
        final data = deliveryDoc.data()!;
        
        // ตรวจสอบข้อมูลการรับรถ
        if (data['pickup'] != null) {
          final pickupData = data['pickup'] as Map<String, dynamic>;
          if (pickupData['memberId'] == memberId) {
            pickup = VehicleDelivery.fromMap(pickupData, '${deliveryDoc.id}_pickup');
          }
        }
        
        // ตรวจสอบข้อมูลการส่งรถ
        if (data['return'] != null) {
          final returnData = data['return'] as Map<String, dynamic>;
          if (returnData['memberId'] == memberId) {
            returnVehicle = VehicleDelivery.fromMap(returnData, '${deliveryDoc.id}_return');
          }
        }
      }

      print('Today delivery loaded - Pickup: ${pickup?.id}, Return: ${returnVehicle?.id}');
      return {
        'pickup': pickup,
        'return': returnVehicle,
      };
    } catch (e) {
      print('Error loading today delivery: $e');
      throw Exception('ไม่สามารถโหลดข้อมูลการรับ-ส่งรถได้: $e');
    }
  }

  // รับตำแหน่ง GPS ปัจจุบัน
  Future<Position> getCurrentLocation() async {
    try {
      print('Getting current location...');
      
      // ตรวจสอบการอนุญาต
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('บริการตำแหน่งไม่เปิดใช้งาน');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('ไม่ได้รับอนุญาตการเข้าถึงตำแหน่ง');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('การเข้าถึงตำแหน่งถูกปฏิเสธอย่างถาวร');
      }

      // รับตำแหน่งปัจจุบัน
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 30),
      );

      print('Location obtained: ${position.latitude}, ${position.longitude}');
      return position;
    } catch (e) {
      print('Error getting location: $e');
      throw Exception('ไม่สามารถรับตำแหน่ง GPS ได้: $e');
    }
  }

  // อัพโหลดรูปภาพไปยัง Firebase Storage
  Future<String> uploadDeliveryImage(File imageFile, String memberId, String vehicleId, VehicleDeliveryType type) async {
    try {
      print('Uploading delivery image...');
      
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${memberId}_${vehicleId}_${type.toString()}_$timestamp.jpg';
      final storageRef = _storage.ref().child('vehicle_deliveries/$fileName');

      final uploadTask = storageRef.putFile(imageFile);
      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();

      print('Image uploaded successfully: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Error uploading image: $e');
      throw Exception('ไม่สามารถอัพโหลดรูปภาพได้: $e');
    }
  }

  // บันทึกการรับ-ส่งรถ
  Future<void> recordDelivery({
    required Member member,
    required Vehicle vehicle,
    required VehicleDeliveryType type,
    required int mileage,
    required Position position,
    File? image,
    String? notes,
  }) async {
    try {
      print('Recording vehicle delivery...');
      
      // ตรวจสอบว่าสามารถทำรายการได้หรือไม่
      final todayDelivery = await getTodayDelivery(member.id, vehicle.licenseNumber);
      
      if (type == VehicleDeliveryType.pickup && todayDelivery['pickup'] != null) {
        throw Exception('วันนี้ได้รับรถแล้ว');
      }
      
      if (type == VehicleDeliveryType.returnVehicle && todayDelivery['pickup'] == null) {
        throw Exception('ต้องรับรถก่อนจึงจะสามารถส่งรถได้');
      }
      
      if (type == VehicleDeliveryType.returnVehicle && todayDelivery['return'] != null) {
        throw Exception('วันนี้ได้ส่งรถแล้ว');
      }

      // อัพโหลดรูปภาพ (ถ้ามี)
      String? imageUrl;
      if (image != null) {
        imageUrl = await uploadDeliveryImage(image, member.id, vehicle.id, type);
      }

      // สร้าง VehicleDelivery object
      final delivery = VehicleDelivery(
        id: '', // จะได้จาก Firestore
        memberId: member.id,
        vehicleId: vehicle.id,
        vehicleLicensePlate: vehicle.licenseNumber,
        vehicleMileage: mileage,
        type: type,
        timestamp: DateTime.now(),
        latitude: position.latitude,
        longitude: position.longitude,
        imageUrl: imageUrl,
        notes: notes,
        createdAt: DateTime.now(),
      );

      // สร้าง date key สำหรับวันที่
      final dateKey = _formatDateKey(DateTime.now());
      
      // กำหนด field name ตามประเภท
      final fieldName = type == VehicleDeliveryType.pickup ? 'pickup' : 'return';
      
      // บันทึกลง Firestore: Logistics > delivery > ทะเบียนรถ > วันที่ > field
      await _firestore
          .collection('Logistics')
          .doc('delivery')
          .collection(vehicle.licenseNumber)
          .doc(dateKey)
          .set({
            fieldName: delivery.toMap(),
          }, SetOptions(merge: true));
      
      print('Vehicle delivery recorded successfully');
    } catch (e) {
      print('Error recording delivery: $e');
      rethrow;
    }
  }

  // ดึงประวัติการรับ-ส่งรถล่าสุด
  Future<List<VehicleDelivery>> getRecentDeliveries(String memberId, {int limit = 10}) async {
    try {
      print('Loading recent deliveries for member: $memberId');
      
      final List<VehicleDelivery> allDeliveries = [];
      
      // ดึงข้อมูลรถทั้งหมดที่เป็น 'รถร่วมวังเภสัช'
      final vehiclesSnapshot = await _firestore
          .collection('vehicles')
          .where('vehicleType', isEqualTo: 'รถร่วมวังเภสัช')
          .where('isActive', isEqualTo: true)
          .get();
      
      // วนลูปดึงข้อมูลจากแต่ละทะเบียนรถ
      for (final vehicleDoc in vehiclesSnapshot.docs) {
        final vehicleData = vehicleDoc.data();
        final licensePlate = vehicleData['licenseNumber'] as String;
        
        // ดึงข้อมูลการรับ-ส่งรถจาก collection ของทะเบียนรถนี้
        final deliverySnapshot = await _firestore
            .collection('Logistics')
            .doc('delivery')
            .collection(licensePlate)
            .orderBy(FieldPath.documentId, descending: true)
            .limit(30) // จำกัดจำนวนวันที่ดึง
            .get();
        
        // ประมวลผลข้อมูลในแต่ละวัน
        for (final dayDoc in deliverySnapshot.docs) {
          final dayData = dayDoc.data();
          
          // ตรวจสอบข้อมูลการรับรถ
          if (dayData['pickup'] != null) {
            final pickupData = dayData['pickup'] as Map<String, dynamic>;
            if (pickupData['memberId'] == memberId) {
              final pickup = VehicleDelivery.fromMap(pickupData, '${dayDoc.id}_pickup');
              allDeliveries.add(pickup);
            }
          }
          
          // ตรวจสอบข้อมูลการส่งรถ
          if (dayData['return'] != null) {
            final returnData = dayData['return'] as Map<String, dynamic>;
            if (returnData['memberId'] == memberId) {
              final returnDelivery = VehicleDelivery.fromMap(returnData, '${dayDoc.id}_return');
              allDeliveries.add(returnDelivery);
            }
          }
        }
      }
      
      // เรียงลำดับตามเวลาล่าสุด และจำกัดจำนวน
      allDeliveries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final deliveries = allDeliveries.take(limit).toList();

      print('Loaded ${deliveries.length} recent deliveries');
      return deliveries;
    } catch (e) {
      print('Error loading recent deliveries: $e');
      throw Exception('ไม่สามารถโหลดประวัติการรับ-ส่งรถได้: $e');
    }
  }

  // ตรวจสอบว่าสามารถรับรถได้หรือไม่
  Future<bool> canPickupVehicle(String memberId, String licensePlate) async {
    try {
      final todayDelivery = await getTodayDelivery(memberId, licensePlate);
      return todayDelivery['pickup'] == null;
    } catch (e) {
      print('Error checking pickup availability: $e');
      return false;
    }
  }

  // ตรวจสอบว่าสามารถส่งรถได้หรือไม่
  Future<bool> canReturnVehicle(String memberId, String licensePlate) async {
    try {
      final todayDelivery = await getTodayDelivery(memberId, licensePlate);
      return todayDelivery['pickup'] != null && todayDelivery['return'] == null;
    } catch (e) {
      print('Error checking return availability: $e');
      return false;
    }
  }
}