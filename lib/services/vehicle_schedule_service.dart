import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import '../models/member.dart';
import '../models/vehicle.dart';
import '../models/vehicle_schedule.dart';

class VehicleScheduleService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // บันทึกตารางการเดินรถ
  Future<void> recordSchedule({
    required Member member,
    required Vehicle vehicle,
    required String routeName,
    required VehicleScheduleType type,
    required int mileage,
    required Position position,
    String? notes,
  }) async {
    try {
      print('Schedule recording request: ${type.name} for ${member.id} - Vehicle: ${vehicle.licenseNumber} - Route: $routeName');
      
      // *** ปิดการบันทึกลง vehicle_schedules collection เพราะมีการบันทึกใน Logistics collection แล้ว ***
      // final schedule = VehicleSchedule(
      //   id: '', // จะถูกสร้างโดย Firestore
      //   memberId: member.id,
      //   vehicleId: vehicle.id,
      //   routeId: routeName, // ใช้ routeName แทน route.id
      //   type: type,
      //   mileage: mileage,
      //   latitude: position.latitude,
      //   longitude: position.longitude,
      //   timestamp: DateTime.now(),
      //   notes: notes,
      // );

      // await _firestore
      //     .collection('vehicle_schedules')
      //     .add(schedule.toFirestore());

      print('Schedule recording completed successfully (stored in Logistics collection)');
    } catch (e) {
      print('Error recording schedule: $e');
      throw Exception('ไม่สามารถบันทึกตารางการเดินรถได้: $e');
    }
  }

  // ดึงตารางการเดินรถล่าสุด (ไม่จำกัดวัน)
  Future<Map<String, VehicleSchedule?>> getLatestSchedule(
    String memberId,
    String vehicleId,
    String routeId,
  ) async {
    try {
      print('Getting latest schedule for member: $memberId, vehicle: $vehicleId, route: $routeId');
      
      // ดึงข้อมูลโดยใช้ query แบบง่าย เพื่อหลีกเลี่ยง composite index
      final querySnapshot = await _firestore
          .collection('vehicle_schedules')
          .where('memberId', isEqualTo: memberId)
          .limit(50) // เพิ่มขีดจำกัดเพื่อให้แน่ใจว่าได้ข้อมูลเพียงพอ
          .get();

      print('Found ${querySnapshot.docs.length} schedule records');

      Map<String, VehicleSchedule?> latestSchedule = {
        'startWork': null,
        'endWork': null,
      };

      // กรองข้อมูลใน memory แทนการใช้ Firebase query ที่ซับซ้อน
      final filteredDocs = querySnapshot.docs.where((doc) {
        final data = doc.data();
        return data['vehicleId'] == vehicleId && data['routeId'] == routeId;
      }).toList();

      // เรียงลำดับตาม timestamp ใน memory (descending)
      filteredDocs.sort((a, b) {
        final aTimestamp = (a.data()['timestamp'] as Timestamp).toDate();
        final bTimestamp = (b.data()['timestamp'] as Timestamp).toDate();
        return bTimestamp.compareTo(aTimestamp); // descending
      });

      print('Filtered to ${filteredDocs.length} matching records');

      for (var doc in filteredDocs) {
        final schedule = VehicleSchedule.fromFirestore(doc);
        print('Processing schedule: ${schedule.type.name} at ${schedule.timestamp}');
        
        if (schedule.type == VehicleScheduleType.startWork && latestSchedule['startWork'] == null) {
          latestSchedule['startWork'] = schedule;
          print('Found startWork: ${schedule.timestamp}');
        } else if (schedule.type == VehicleScheduleType.endWork && latestSchedule['endWork'] == null) {
          latestSchedule['endWork'] = schedule;
          print('Found endWork: ${schedule.timestamp}');
        }

        // หยุดหากพบทั้งสองประเภทแล้ว
        if (latestSchedule['startWork'] != null && latestSchedule['endWork'] != null) {
          break;
        }
      }

      // ตรวจสอบลำดับเวลา: ถ้า endWork ใหม่กว่า startWork แสดงว่าได้ส่งงานแล้ว
      if (latestSchedule['startWork'] != null && latestSchedule['endWork'] != null) {
        if (latestSchedule['endWork']!.timestamp.isAfter(latestSchedule['startWork']!.timestamp)) {
          // ส่งงานแล้ว - เคลียร์ startWork เพื่อให้เริ่มงานใหม่ได้
          print('EndWork is newer than startWork - clearing startWork');
          latestSchedule['startWork'] = null;
        } else {
          // ยังไม่ส่งงาน - เคลียร์ endWork
          print('StartWork is newer than endWork - clearing endWork');
          latestSchedule['endWork'] = null;
        }
      }

      print('Final result - startWork: ${latestSchedule['startWork']?.timestamp}, endWork: ${latestSchedule['endWork']?.timestamp}');
      return latestSchedule;
    } catch (e) {
      print('Error getting latest schedule: $e');
      // Return empty result instead of throwing exception
      return {
        'startWork': null,
        'endWork': null,
      };
    }
  }

  // ดึงตารางการเดินรถวันนี้
  Future<Map<String, VehicleSchedule?>> getTodaySchedule(
    String memberId,
    String vehicleId,
    String routeId,
  ) async {
    try {
      final today = DateTime.now();
      final startOfDay = DateTime(today.year, today.month, today.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      // ใช้ query แบบง่ายและกรองใน memory
      final querySnapshot = await _firestore
          .collection('vehicle_schedules')
          .where('memberId', isEqualTo: memberId)
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('timestamp', isLessThan: Timestamp.fromDate(endOfDay))
          .get();

      // กรองข้อมูลใน memory
      final filteredDocs = querySnapshot.docs.where((doc) {
        final data = doc.data();
        return data['vehicleId'] == vehicleId && data['routeId'] == routeId;
      }).toList();

      // เรียงลำดับตาม timestamp ใน memory
      filteredDocs.sort((a, b) {
        final aTimestamp = (a.data()['timestamp'] as Timestamp).toDate();
        final bTimestamp = (b.data()['timestamp'] as Timestamp).toDate();
        return bTimestamp.compareTo(aTimestamp); // descending
      });

      Map<String, VehicleSchedule?> todaySchedule = {
        'startWork': null,
        'endWork': null,
      };

      for (var doc in filteredDocs) {
        final schedule = VehicleSchedule.fromFirestore(doc);
        
        if (schedule.type == VehicleScheduleType.startWork && todaySchedule['startWork'] == null) {
          todaySchedule['startWork'] = schedule;
        } else if (schedule.type == VehicleScheduleType.endWork && todaySchedule['endWork'] == null) {
          todaySchedule['endWork'] = schedule;
        }
      }

      return todaySchedule;
    } catch (e) {
      print('Error getting today schedule: $e');
      // Return empty result instead of throwing exception
      return {
        'startWork': null,
        'endWork': null,
      };
    }
  }

  // ดึงประวัติตารางการเดินรถล่าสุด
  Future<List<VehicleSchedule>> getRecentSchedules(String memberId) async {
    try {
      // ใช้ query แบบง่ายและเรียงลำดับใน memory
      final querySnapshot = await _firestore
          .collection('vehicle_schedules')
          .where('memberId', isEqualTo: memberId)
          .limit(30) // ดึงมากขึ้นเพื่อให้แน่ใจว่าได้ข้อมูลเพียงพอ
          .get();

      // แปลงเป็น VehicleSchedule objects และเรียงลำดับ
      final schedules = querySnapshot.docs
          .map((doc) => VehicleSchedule.fromFirestore(doc))
          .toList();

      // เรียงลำดับตาม timestamp ใน memory (descending)
      schedules.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      // ส่งกลับ 10 รายการแรก
      return schedules.take(10).toList();
    } catch (e) {
      print('Error getting recent schedules: $e');
      return [];
    }
  }

  // ดึงตำแหน่ง GPS ปัจจุบัน
  Future<Position> getCurrentLocation() async {
    try {
      print('Starting GPS location request...');
      
      // ตรวจสอบสิทธิ์การเข้าถึงตำแหน่ง
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      print('Location service enabled: $serviceEnabled');
      
      if (!serviceEnabled) {
        throw Exception('GPS_SERVICE_DISABLED');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      print('Current permission: $permission');
      
      if (permission == LocationPermission.denied) {
        print('Requesting location permission...');
        permission = await Geolocator.requestPermission();
        print('Permission after request: $permission');
        
        if (permission == LocationPermission.denied) {
          throw Exception('PERMISSION_DENIED');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('PERMISSION_DENIED_FOREVER');
      }

      print('Getting current position...');
      
      // ดึงตำแหน่งปัจจุบันพร้อม timeout
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10), // เพิ่ม timeout ที่ระดับ method
      );

      print('GPS position obtained: ${position.latitude}, ${position.longitude}');
      print('GPS accuracy: ${position.accuracy} meters');
      
      return position;
    } catch (e) {
      print('Error in getCurrentLocation: $e');
      
      // จัดการ error ตามประเภท
      if (e.toString().contains('GPS_SERVICE_DISABLED')) {
        throw Exception('บริการ GPS ไม่เปิดใช้งาน กรุณาเปิดใช้งาน GPS ในการตั้งค่า');
      } else if (e.toString().contains('PERMISSION_DENIED_FOREVER')) {
        throw Exception('การเข้าถึงตำแหน่งถูกปฏิเสธอย่างถาวร กรุณาไปที่การตั้งค่าแอพเพื่ออนุญาต');
      } else if (e.toString().contains('PERMISSION_DENIED')) {
        throw Exception('ไม่ได้รับอนุญาตให้เข้าถึงตำแหน่ง กรุณาอนุญาตการเข้าถึงตำแหน่ง');
      } else if (e.toString().contains('TimeoutException') || e.toString().contains('timeLimit')) {
        throw Exception('GPS timeout - ไม่สามารถหาตำแหน่งได้ภายในเวลาที่กำหนด โปรดลองใหม่');
      } else {
        throw Exception('เกิดข้อผิดพลาดในการดึงตำแหน่ง: ${e.toString()}');
      }
    }
  }

  // ตรวจสอบว่าสามารถเริ่มงานได้หรือไม่
  Future<bool> canStartWork(String memberId, String vehicleId, String routeId) async {
    try {
      final todaySchedule = await getTodaySchedule(memberId, vehicleId, routeId);
      return todaySchedule['startWork'] == null;
    } catch (e) {
      print('Error checking can start work: $e');
      return false;
    }
  }

  // ตรวจสอบว่าสามารถส่งงานได้หรือไม่
  Future<bool> canEndWork(String memberId, String vehicleId, String routeId) async {
    try {
      final todaySchedule = await getTodaySchedule(memberId, vehicleId, routeId);
      return todaySchedule['startWork'] != null && todaySchedule['endWork'] == null;
    } catch (e) {
      print('Error checking can end work: $e');
      return false;
    }
  }


}