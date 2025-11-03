import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/fuel_consumption.dart';

class FuelConsumptionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // บันทึกข้อมูลการเติมน้ำมัน
  Future<void> addFuelConsumption(FuelConsumption fuelConsumption) async {
    try {
      print('FuelConsumptionService: Adding fuel consumption record');
      
      // สร้าง path: Logistics > Fuel Consumption > ทะเบียนรถ > วันที่
      final String dateKey = _formatDateKey(fuelConsumption.recordedAt);
      
      await _firestore
          .collection('Logistics')
          .doc('Fuel Consumption')
          .collection(fuelConsumption.vehicleLicense)
          .doc(dateKey)
          .set(fuelConsumption.toMap());
      
      print('FuelConsumptionService: Fuel consumption record added successfully');
    } catch (e) {
      print('FuelConsumptionService: Error adding fuel consumption: $e');
      throw Exception('Failed to add fuel consumption record: $e');
    }
  }

  // อัปโหลดรูปภาพ
  Future<String> uploadImage(File imageFile, String vehicleLicense, String imageType, String recordId) async {
    try {
      print('FuelConsumptionService: Uploading $imageType image for $vehicleLicense');
      
      final String fileName = '${vehicleLicense}_${imageType}_${recordId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final Reference ref = _storage.ref().child('fuel_consumption/$vehicleLicense/$fileName');
      
      final UploadTask uploadTask = ref.putFile(imageFile);
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      
      print('FuelConsumptionService: Image uploaded successfully: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('FuelConsumptionService: Error uploading image: $e');
      throw Exception('Failed to upload image: $e');
    }
  }

  // ดึงประวัติการเติมน้ำมันของรถ
  Future<List<FuelConsumption>> getFuelConsumptionHistory(String vehicleLicense) async {
    try {
      print('FuelConsumptionService: Fetching fuel consumption history for $vehicleLicense');
      
      final QuerySnapshot snapshot = await _firestore
          .collection('Logistics')
          .doc('Fuel Consumption')
          .collection(vehicleLicense)
          .orderBy(FieldPath.documentId, descending: true)
          .get();
      
      final List<FuelConsumption> records = snapshot.docs
          .map((doc) => FuelConsumption.fromMap(doc.data() as Map<String, dynamic>))
          .toList();
      
      // เรียงข้อมูลตาม recordedAt
      records.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
      
      print('FuelConsumptionService: Found ${records.length} fuel consumption records');
      return records;
    } catch (e) {
      print('FuelConsumptionService: Error fetching fuel consumption history: $e');
      throw Exception('Failed to fetch fuel consumption history: $e');
    }
  }

  // ดึงข้อมูลการเติมน้ำมันล่าสุด
  Future<FuelConsumption?> getLatestFuelConsumption(String vehicleLicense) async {
    try {
      print('FuelConsumptionService: Fetching latest fuel consumption for $vehicleLicense');
      
      final QuerySnapshot snapshot = await _firestore
          .collection('Logistics')
          .doc('Fuel Consumption')
          .collection(vehicleLicense)
          .orderBy(FieldPath.documentId, descending: true)
          .limit(1)
          .get();
      
      if (snapshot.docs.isNotEmpty) {
        final FuelConsumption record = FuelConsumption.fromMap(
          snapshot.docs.first.data() as Map<String, dynamic>
        );
        print('FuelConsumptionService: Latest record found: ${record.mileageReading} km');
        return record;
      }
      
      print('FuelConsumptionService: No fuel consumption records found');
      return null;
    } catch (e) {
      print('FuelConsumptionService: Error fetching latest fuel consumption: $e');
      throw Exception('Failed to fetch latest fuel consumption: $e');
    }
  }

  // ดึงสถิติการใช้น้ำมัน
  Future<Map<String, dynamic>> getFuelStatistics(String vehicleLicense) async {
    try {
      print('FuelConsumptionService: Calculating fuel statistics for $vehicleLicense');
      
      final List<FuelConsumption> records = await getFuelConsumptionHistory(vehicleLicense);
      
      if (records.isEmpty) {
        return {
          'totalFuel': 0.0,
          'totalDistance': 0.0,
          'averageFuelConsumption': 0.0,
          'recordCount': 0,
        };
      }
      
      // คำนวณสถิติ
      double totalFuel = 0.0;
      double totalDistance = 0.0;
      
      for (int i = 0; i < records.length; i++) {
        totalFuel += records[i].fuelAmount;
        
        if (i < records.length - 1) {
          // คำนวณระยะทางจากการอ่านไมค์
          double distance = records[i].mileageReading - records[i + 1].mileageReading;
          if (distance > 0) {
            totalDistance += distance;
          }
        }
      }
      
      double averageFuelConsumption = totalDistance > 0 ? totalDistance / totalFuel : 0.0;
      
      final Map<String, dynamic> statistics = {
        'totalFuel': totalFuel,
        'totalDistance': totalDistance,
        'averageFuelConsumption': averageFuelConsumption,
        'recordCount': records.length,
      };
      
      print('FuelConsumptionService: Statistics calculated: $statistics');
      return statistics;
    } catch (e) {
      print('FuelConsumptionService: Error calculating fuel statistics: $e');
      throw Exception('Failed to calculate fuel statistics: $e');
    }
  }

  // ลบข้อมูลการเติมน้ำมัน
  Future<void> deleteFuelConsumption(String vehicleLicense, String dateKey) async {
    try {
      print('FuelConsumptionService: Deleting fuel consumption record: $vehicleLicense/$dateKey');
      
      await _firestore
          .collection('Logistics')
          .doc('Fuel Consumption')
          .collection(vehicleLicense)
          .doc(dateKey)
          .delete();
      
      print('FuelConsumptionService: Fuel consumption record deleted successfully');
    } catch (e) {
      print('FuelConsumptionService: Error deleting fuel consumption: $e');
      throw Exception('Failed to delete fuel consumption record: $e');
    }
  }

  // ฟังก์ชัน helper สำหรับสร้าง date key
  String _formatDateKey(DateTime dateTime) {
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')}_${dateTime.hour.toString().padLeft(2, '0')}-${dateTime.minute.toString().padLeft(2, '0')}-${dateTime.second.toString().padLeft(2, '0')}';
  }
}
