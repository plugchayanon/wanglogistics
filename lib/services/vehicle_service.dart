import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/vehicle.dart';

class VehicleService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// บันทึกข้อมูลทะเบียนรถ
  Future<void> addVehicle(Vehicle vehicle) async {
    try {
      await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .doc(vehicle.licenseNumber)
          .set(vehicle.toMap());
      
      print('Vehicle ${vehicle.licenseNumber} added successfully');
    } catch (e) {
      print('Error adding vehicle: $e');
      throw Exception('Failed to add vehicle: $e');
    }
  }

  /// อัปโหลดรูปภาพไป Firebase Storage
  Future<String?> uploadImage(File imageFile, String licenseNumber, String imageType) async {
    try {
      final fileName = '${licenseNumber}_${imageType}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = _storage.ref().child('vehicles/$licenseNumber/$fileName');
      
      final uploadTask = ref.putFile(imageFile);
      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      print('Image uploaded successfully: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Error uploading image: $e');
      return null;
    }
  }

  /// ดึงข้อมูลทะเบียนรถทั้งหมด
  Future<List<Vehicle>> getAllVehicles() async {
    try {
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => Vehicle.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      print('Error getting vehicles: $e');
      return [];
    }
  }

  /// ดึงข้อมูลทะเบียนรถตามหมายเลข
  Future<Vehicle?> getVehicleByLicense(String licenseNumber) async {
    try {
      final doc = await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .doc(licenseNumber)
          .get();

      if (doc.exists) {
        return Vehicle.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      print('Error getting vehicle: $e');
      return null;
    }
  }

  /// อัปเดทข้อมูลทะเบียนรถ
  Future<void> updateVehicle(Vehicle vehicle) async {
    try {
      await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .doc(vehicle.licenseNumber)
          .update(vehicle.toMap());
      
      print('Vehicle ${vehicle.licenseNumber} updated successfully');
    } catch (e) {
      print('Error updating vehicle: $e');
      throw Exception('Failed to update vehicle: $e');
    }
  }

  /// ดึงรายการหมายเลขทะเบียนรถทั้งหมด
  Future<List<String>> getAllLicenseNumbers() async {
    try {
      print('Fetching all license numbers from Firebase...');
      
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .get();

      print('Found ${querySnapshot.docs.length} documents in Firebase');
      
      final licenseNumbers = querySnapshot.docs
          .map((doc) => doc.id)
          .toList();
          
      print('License numbers: $licenseNumbers');
      
      return licenseNumbers;
    } catch (e) {
      print('Error getting license numbers: $e');
      return [];
    }
  }

  /// ตรวจสอบว่าทะเบียนรถมีอยู่แล้วหรือไม่
  Future<bool> vehicleExists(String licenseNumber) async {
    try {
      final doc = await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .doc(licenseNumber)
          .get();

      return doc.exists;
    } catch (e) {
      print('Error checking vehicle existence: $e');
      return false;
    }
  }

  /// ลบข้อมูลทะเบียนรถ
  Future<void> deleteVehicle(String licenseNumber) async {
    try {
      await _firestore
          .collection('Logistics')
          .doc('Car License')
          .collection('ทะเบียนรถ')
          .doc(licenseNumber)
          .delete();

      // ลบรูปภาพใน Storage ด้วย
      final ref = _storage.ref().child('vehicles/$licenseNumber');
      final listResult = await ref.listAll();
      
      for (final item in listResult.items) {
        await item.delete();
      }
      
      print('Vehicle $licenseNumber deleted successfully');
    } catch (e) {
      print('Error deleting vehicle: $e');
      throw Exception('Failed to delete vehicle: $e');
    }
  }

  /// ดึงรถที่เลือกจาก SharedPreferences
  Future<Vehicle?> getSelectedVehicle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final selectedLicenseNumber = prefs.getString('selectedVehicle');
      
      if (selectedLicenseNumber != null) {
        print('Found selected vehicle in storage: $selectedLicenseNumber');
        
        // ดึงข้อมูลรถจาก Firestore
        final doc = await _firestore
            .collection('Logistics')
            .doc('Car License')
            .collection('ทะเบียนรถ')
            .doc(selectedLicenseNumber)
            .get();
            
        if (doc.exists) {
          final vehicle = Vehicle.fromMap(doc.data()!, doc.id);
          print('Successfully loaded vehicle: ${vehicle.licenseNumber}');
          return vehicle;
        } else {
          print('Vehicle $selectedLicenseNumber not found in Firestore');
          // ลบข้อมูลที่ไม่มีอยู่แล้ว
          await prefs.remove('selectedVehicle');
          return null;
        }
      } else {
        print('No selected vehicle in storage');
        return null;
      }
    } catch (e) {
      print('Error getting selected vehicle: $e');
      return null;
    }
  }

  /// บันทึกรถที่เลือกลง SharedPreferences
  Future<void> setSelectedVehicle(String licenseNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selectedVehicle', licenseNumber);
      print('Selected vehicle saved: $licenseNumber');
    } catch (e) {
      print('Error saving selected vehicle: $e');
    }
  }

  /// ลบรถที่เลือกจาก SharedPreferences
  Future<void> clearSelectedVehicle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('selectedVehicle');
      print('Selected vehicle cleared');
    } catch (e) {
      print('Error clearing selected vehicle: $e');
    }
  }
}
