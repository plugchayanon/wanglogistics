import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:io';
import 'dart:typed_data';
import '../models/timeline_entry.dart';
import '../models/shipping_item.dart';
import '../models/member.dart';

class TimelineService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// อัปโหลดรูปภาพลง Firebase Storage
  Future<List<String>?> _uploadPhotos(List<String> photoPaths, String customerCode, String timestamp) async {
    try {
      final List<String> downloadUrls = [];
      
      for (int i = 0; i < photoPaths.length; i++) {
        final file = File(photoPaths[i]);
        if (!await file.exists()) continue;
        
        final fileName = 'timeline_photo_${timestamp}_$i.jpg';
        final storageRef = _storage
            .ref()
            .child('timeline')
            .child(customerCode)
            .child('photos')
            .child(fileName);
            
        final uploadTask = await storageRef.putFile(file);
        final downloadUrl = await uploadTask.ref.getDownloadURL();
        downloadUrls.add(downloadUrl);
      }
      
      return downloadUrls;
    } catch (e) {
      print('❌ Error uploading photos: $e');
      return null;
    }
  }

  /// อัปโหลดลายเซ็นลง Firebase Storage
  Future<String?> _uploadSignature(Uint8List signatureData, String customerCode, String timestamp) async {
    try {
      final fileName = 'timeline_signature_$timestamp.png';
      final storageRef = _storage
          .ref()
          .child('timeline')
          .child(customerCode)
          .child('signatures')
          .child(fileName);
          
      final uploadTask = await storageRef.putData(signatureData);
      final downloadUrl = await uploadTask.ref.getDownloadURL();
      
      return downloadUrl;
    } catch (e) {
      print('❌ Error uploading signature: $e');
      return null;
    }
  }

  /// บันทึก Timeline Entry
  /// Path: Logistics/timeline/{customerCode}/{dateKey}/{entryId}
  Future<bool> addTimelineEntry(TimelineEntry entry) async {
    try {
      final docRef = _firestore
          .collection('Logistics')
          .doc('timeline')
          .collection(entry.customerCode)
          .doc(entry.dateKey)
          .collection('entries')
          .doc();

      await docRef.set(entry.toFirestore());
      
      print('📝 Timeline entry saved: ${entry.status.displayName} for ${entry.customerName}');
      return true;
    } catch (e) {
      print('❌ Error saving timeline entry: $e');
      return false;
    }
  }

  /// บันทึก Timeline สำหรับการรับพัสดุ (Pickup)
  Future<bool> recordPickupEvent({
    required ShippingItem shippingItem,
    required Member member,
    String? note,
    List<String>? photoPaths,
    Uint8List? signatureData,
  }) async {
    try {
      // ดึงตำแหน่ง GPS
      final location = await _getCurrentLocation();
      final address = await _getAddressFromLocation(location);

      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      
      // อัปโหลดรูปภาพ (ถ้ามี)
      List<String>? photoUrls;
      if (photoPaths != null && photoPaths.isNotEmpty) {
        photoUrls = await _uploadPhotos(photoPaths, shippingItem.memCode, timestamp);
      }
      
      // อัปโหลดลายเซ็น (ถ้ามี)
      String? signatureUrl;
      if (signatureData != null) {
        signatureUrl = await _uploadSignature(signatureData, shippingItem.memCode, timestamp);
      }

      final entry = TimelineEntry(
        id: '',
        customerCode: shippingItem.memCode,
        customerName: shippingItem.memName,
        employeeId: member.id,
        status: TimelineStatus.pickup,
        timestamp: DateTime.now(),
        shipmentCount: shippingItem.shipmentNumbers.length,
        latitude: location?.latitude,
        longitude: location?.longitude,
        address: address,
        note: note,
        photos: photoUrls,
        signatureUrl: signatureUrl,
      );

      return await addTimelineEntry(entry);
    } catch (e) {
      print('❌ Error recording pickup event: $e');
      return false;
    }
  }

  /// บันทึก Timeline สำหรับการเริ่มจัดส่ง (Shipping)
  Future<bool> recordShippingEvent({
    required ShippingItem shippingItem,
    required Member member,
    String? note,
    List<String>? photoPaths,
    Uint8List? signatureData,
  }) async {
    try {
      // ดึงตำแหน่ง GPS
      final location = await _getCurrentLocation();
      final address = await _getAddressFromLocation(location);

      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      
      // อัปโหลดรูปภาพ (ถ้ามี)
      List<String>? photoUrls;
      if (photoPaths != null && photoPaths.isNotEmpty) {
        photoUrls = await _uploadPhotos(photoPaths, shippingItem.memCode, timestamp);
      }
      
      // อัปโหลดลายเซ็น (ถ้ามี)
      String? signatureUrl;
      if (signatureData != null) {
        signatureUrl = await _uploadSignature(signatureData, shippingItem.memCode, timestamp);
      }

      final entry = TimelineEntry(
        id: '',
        customerCode: shippingItem.memCode,
        customerName: shippingItem.memName,
        employeeId: member.id,
        status: TimelineStatus.shipping,
        timestamp: DateTime.now(),
        shipmentCount: shippingItem.shipmentNumbers.length,
        latitude: location?.latitude,
        longitude: location?.longitude,
        address: address,
        note: note,
        photos: photoUrls,
        signatureUrl: signatureUrl,
      );

      return await addTimelineEntry(entry);
    } catch (e) {
      print('❌ Error recording shipping event: $e');
      return false;
    }
  }

  /// บันทึก Timeline สำหรับการจัดส่งสำเร็จ (Delivered)
  Future<bool> recordDeliveryEvent({
    required ShippingItem shippingItem,
    required Member member,
    String? note,
    List<String>? photoPaths,
    Uint8List? signatureData,
  }) async {
    try {
      // ดึงตำแหน่ง GPS
      final location = await _getCurrentLocation();
      final address = await _getAddressFromLocation(location);

      final timestamp = DateTime.now().millisecondsSinceEpoch.toString();
      
      // อัปโหลดรูปภาพ (ถ้ามี)
      List<String>? photoUrls;
      if (photoPaths != null && photoPaths.isNotEmpty) {
        photoUrls = await _uploadPhotos(photoPaths, shippingItem.memCode, timestamp);
      }
      
      // อัปโหลดลายเซ็น (ถ้ามี)
      String? signatureUrl;
      if (signatureData != null) {
        signatureUrl = await _uploadSignature(signatureData, shippingItem.memCode, timestamp);
      }

      final entry = TimelineEntry(
        id: '',
        customerCode: shippingItem.memCode,
        customerName: shippingItem.memName,
        employeeId: member.id,
        status: TimelineStatus.delivered,
        timestamp: DateTime.now(),
        shipmentCount: shippingItem.shipmentNumbers.length,
        latitude: location?.latitude,
        longitude: location?.longitude,
        address: address,
        note: note,
        photos: photoUrls,
        signatureUrl: signatureUrl,
      );

      return await addTimelineEntry(entry);
    } catch (e) {
      print('❌ Error recording delivery event: $e');
      return false;
    }
  }

  /// ดึงข้อมูล Timeline ของลูกค้า
  Future<List<TimelineEntry>> getCustomerTimeline(
    String customerCode, {
    DateTime? fromDate,
    DateTime? toDate,
    int limit = 50,
  }) async {
    try {
      final entries = <TimelineEntry>[];
      
      // กำหนดช่วงวันที่
      final dates = _getDateRange(fromDate, toDate);
      
      for (final dateKey in dates) {
        final snapshot = await _firestore
            .collection('Logistics')
            .doc('timeline')
            .collection(customerCode)
            .doc(dateKey)
            .collection('entries')
            .orderBy('timestamp', descending: true)
            .limit(limit)
            .get();

        for (final doc in snapshot.docs) {
          if (doc.exists) {
            final entry = TimelineEntry.fromFirestore(doc.id, doc.data());
            entries.add(entry);
          }
        }
      }

      // เรียงตามเวลาล่าสุด
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      
      return entries.take(limit).toList();
    } catch (e) {
      print('❌ Error getting customer timeline: $e');
      return [];
    }
  }

  /// ดึงข้อมูล Timeline ทั้งหมดของวันนี้
  Future<List<TimelineEntry>> getTodayTimeline({
    String? employeeId,
    TimelineStatus? status,
    int limit = 100,
  }) async {
    try {
      final entries = <TimelineEntry>[];
      final today = DateTime.now();
      final dateKey = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      // สำหรับตอนนี้ ให้ใช้ customer codes ที่รู้จัก
      final knownCustomerCodes = ['00107-03', '00294', '01152', '86152', '09120'];

      for (final customerCode in knownCustomerCodes) {
        Query<Map<String, dynamic>> query = _firestore
            .collection('Logistics')
            .doc('timeline')
            .collection(customerCode)
            .doc(dateKey)
            .collection('entries')
            .orderBy('timestamp', descending: true)
            .limit(limit);

        // Filter by employee if specified
        if (employeeId != null) {
          query = query.where('employeeId', isEqualTo: employeeId);
        }

        // Filter by status if specified
        if (status != null) {
          query = query.where('status', isEqualTo: status.value);
        }

        final snapshot = await query.get();

        for (final doc in snapshot.docs) {
          if (doc.exists) {
            final entry = TimelineEntry.fromFirestore(doc.id, doc.data());
            entries.add(entry);
          }
        }
      }

      // เรียงตามเวลาล่าสุด
      entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      
      return entries.take(limit).toList();
    } catch (e) {
      print('❌ Error getting today timeline: $e');
      return [];
    }
  }

  /// ดึงสถิติ Timeline
  Future<Map<String, int>> getTimelineStats({
    String? employeeId,
    DateTime? date,
  }) async {
    try {
      final targetDate = date ?? DateTime.now();
      final dateKey = '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
      
      int pickupCount = 0;
      int shippingCount = 0;
      int deliveredCount = 0;

      // ใช้ customer codes ที่รู้จัก
      final knownCustomerCodes = ['00107-03', '00294', '01152', '86152', '09120'];

      for (final customerCode in knownCustomerCodes) {
        Query<Map<String, dynamic>> query = _firestore
            .collection('Logistics')
            .doc('timeline')
            .collection(customerCode)
            .doc(dateKey)
            .collection('entries');

        if (employeeId != null) {
          query = query.where('employeeId', isEqualTo: employeeId);
        }

        final snapshot = await query.get();

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final status = data['status'] as String?;
          
          switch (status) {
            case 'pickup':
              pickupCount++;
              break;
            case 'shipping':
              shippingCount++;
              break;
            case 'delivered':
              deliveredCount++;
              break;
          }
        }
      }

      return {
        'pickup': pickupCount,
        'shipping': shippingCount,
        'delivered': deliveredCount,
        'total': pickupCount + shippingCount + deliveredCount,
      };
    } catch (e) {
      print('❌ Error getting timeline stats: $e');
      return {
        'pickup': 0,
        'shipping': 0,
        'delivered': 0,
        'total': 0,
      };
    }
  }

  /// ดึงตำแหน่ง GPS ปัจจุบัน
  Future<Position?> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('⚠️ Location services are disabled');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('⚠️ Location permissions are denied');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print('⚠️ Location permissions are permanently denied');
        return null;
      }

      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
    } catch (e) {
      print('❌ Error getting current location: $e');
      return null;
    }
  }

  /// แปลงพิกัดเป็นที่อยู่
  Future<String?> _getAddressFromLocation(Position? position) async {
    if (position == null) return null;
    
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        return '${place.street ?? ''} ${place.subLocality ?? ''} ${place.locality ?? ''} ${place.administrativeArea ?? ''}'.trim();
      }
    } catch (e) {
      print('❌ Error getting address from location: $e');
    }
    
    return null;
  }

  /// สร้างรายการวันที่ในช่วงที่กำหนด
  List<String> _getDateRange(DateTime? fromDate, DateTime? toDate) {
    final from = fromDate ?? DateTime.now().subtract(const Duration(days: 7));
    final to = toDate ?? DateTime.now();
    
    final dates = <String>[];
    var current = from;
    
    while (current.isBefore(to) || current.isAtSameMomentAs(to)) {
      final dateKey = '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
      dates.add(dateKey);
      current = current.add(const Duration(days: 1));
    }
    
    return dates;
  }
}