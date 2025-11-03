import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/shipping_item.dart';
import 'vehicle_selection_service.dart';
import '../utils/data_cache.dart';

class ShippingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final VehicleSelectionService _selectionService = VehicleSelectionService();

  Future<List<String>> _getSelectedRouteCodes(String userId) async {
    try {
      final allRouteCodes = await _selectionService.getAllSelectedRouteCodes(userId);
      if (allRouteCodes.isNotEmpty) {
        return allRouteCodes;
      }
      
      final mainRouteCode = await _selectionService.getSelectedRouteCode(userId);
      if (mainRouteCode != null && mainRouteCode.isNotEmpty) {
        return [mainRouteCode];
      }
      
      return ['L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8', 'L9', 'L10'];
    } catch (e) {
      return ['L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8', 'L9', 'L10'];
    }
  }

  // ตรวจสอบว่ารายการนี้ได้จัดส่งสำเร็จแล้วหรือไม่
  Future<bool> _isItemDelivered(String memCode, String routeCode, String dateKey) async {
    try {
      print('🔍 Checking delivery status for: $memCode (route: $routeCode, date: $dateKey)');
      
      // ตรวจสอบจาก delivered collection
      final deliveryDoc = await _firestore
          .collection('Logistics')
          .doc('delivered')
          .collection(dateKey)
          .doc(routeCode)
          .collection('customers')
          .doc(memCode)
          .get();
      
      if (deliveryDoc.exists) {
        final data = deliveryDoc.data()!;
        final status = data['status'] ?? '';
        final isDelivered = status == 'delivered' || status == 'completed';
        
        print('📋 Delivered collection status for $memCode: $status (isDelivered: $isDelivered)');
        
        if (isDelivered) {
          print('🚫 Item $memCode is already delivered (status: $status)');
          return true;
        }
      } else {
        print('📄 No delivered document found for $memCode');
      }
      
      return false;
    } catch (e) {
      print('❌ Error checking delivery status for $memCode: $e');
      // ถ้าเกิด error ในการตรวจสอบ ให้ถือว่ายังไม่ได้จัดส่ง
      return false;
    }
  }

  Future<List<ShippingItem>> getRecentShippingItems(String userId) async {
    try {
      print('🔍 Loading shipping items for user: $userId');
      
      // สร้าง cache key
      final now = DateTime.now();
      final dateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final cacheKey = 'shipping_${userId}_${dateKey}';
      
      // ใช้ cache ถ้ามี
      return await DataCache.getCachedShippingItems(
        cacheKey,
        () => _fetchRecentShippingItemsFromFirebase(userId),
      );
    } catch (e) {
      print('❌ Error loading recent shipping items: $e');
      return [];
    }
  }
  
  /// ดึงข้อมูล shipping items จาก Firebase โดยตรง (ไม่ผ่าน cache)
  Future<List<ShippingItem>> _fetchRecentShippingItemsFromFirebase(String userId) async {
    try {
      print('📡 Fetching shipping items from Firebase for user: $userId');
      final allShippingItems = <ShippingItem>[];
      
      print('📅 Searching for recent shipping data (last 3 days)...');
      
      final now = DateTime.now();
      final threeDaysAgo = now.subtract(Duration(days: 3));
      
      for (int dayOffset = 0; dayOffset < 3; dayOffset++) {
        final targetDate = now.subtract(Duration(days: dayOffset));
        final dateKey = '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
        
        print('📅 Scanning date: $dateKey');
        
        try {
          final dayDocRef = _firestore
              .collection('Logistics')
              .doc('shipping')
              .collection(userId)
              .doc(dateKey);
          
          List<String> potentialRouteCodes;
          try {
            potentialRouteCodes = await _getSelectedRouteCodes(userId);
            print('🚚 Using selected route codes: ${potentialRouteCodes.join(", ")}');
          } catch (e) {
            potentialRouteCodes = ['L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8', 'L9', 'L10'];
          }
          
          final availableRouteCodes = <String>[];
          
          for (final routeCode in potentialRouteCodes) {
            try {
              final routeSnapshot = await dayDocRef.collection(routeCode).limit(1).get();
              if (routeSnapshot.docs.isNotEmpty) {
                availableRouteCodes.add(routeCode);
              }
            } catch (e) {
              continue;
            }
          }
          
          if (availableRouteCodes.isEmpty) {
            continue;
          }
          
          for (final routeCode in availableRouteCodes) {
            try {
              final routeRef = dayDocRef.collection(routeCode);
              final customerDocs = await routeRef.get();
              
              if (customerDocs.docs.isEmpty) {
                continue;
              }
              
              for (final customerDoc in customerDocs.docs) {
                final docId = customerDoc.id;
                final data = customerDoc.data();
                
                try {
                  if (data['userId'] != userId) {
                    continue;
                  }
                  
                  String memCode;
                  if (docId.contains('_goods')) {
                    memCode = docId.replaceAll('_goods', '');
                  } else if (docId.contains('_invoices')) {
                    memCode = docId.replaceAll('_invoices', '');
                  } else {
                    memCode = docId;
                  }
                  
                  final scannedShipments = data['scannedShipments'];
                  
                  DateTime shippedTime = DateTime.now();
                  final scannedAt = data['scannedAt'];
                  
                  if (scannedAt is Timestamp) {
                    shippedTime = scannedAt.toDate();
                    if (shippedTime.isBefore(threeDaysAgo)) {
                      continue;
                    }
                  }
                  
                  // ✅ กรองเฉพาะรายการที่ยังไม่จัดส่งสำเร็จ (ซ่อนรายการที่สำเร็จแล้ว)
                  final itemStatus = data['status'] ?? 'shipped';
                  print('📋 Item $memCode status check: $itemStatus');
                  
                  if (itemStatus == 'delivered') {
                    print('🚫 Skipping delivered item: $memCode (status: $itemStatus)');
                    continue;
                  }
                  
                  // ตรวจสอบสถานะจาก delivery collection
                  final isDelivered = await _isItemDelivered(memCode, routeCode, dateKey);
                  if (isDelivered) {
                    print('🚫 Skipping item delivered via delivered system: $memCode');
                    continue;
                  }
                  
                  // ตรวจสอบเพิ่มเติมจาก deliveryPhotos - หากมีรูปถือว่าจัดส่งแล้ว
                  final deliveryPhotos = data['deliveryPhotos'];
                  if (deliveryPhotos != null && deliveryPhotos is List && deliveryPhotos.isNotEmpty) {
                    print('🚫 Skipping item with delivery photos: $memCode (${deliveryPhotos.length} photos)');
                    continue;
                  }
                  
                  // แยกการจัดการ scannedShipments เป็น List และ Map
                  List<String> shipmentList = [];
                  Map<String, bool> scannedMap = {};
                  
                  if (scannedShipments != null) {
                    if (scannedShipments is List) {
                      shipmentList = List<String>.from(scannedShipments);
                      // สร้าง Map จาก List (ถือว่าทุกรายการถูก scan แล้ว)
                      for (final shipment in shipmentList) {
                        scannedMap[shipment] = true;
                      }
                    } else if (scannedShipments is Map) {
                      scannedMap = Map<String, bool>.from(scannedShipments);
                      // สร้าง List จาก Map
                      shipmentList = scannedMap.keys.toList();
                    }
                  }
                  
                  if (shipmentList.isNotEmpty) {
                    final shippingItem = ShippingItem(
                      id: memCode,
                      memCode: memCode,
                      memName: data['memName'] ?? 'ไม่ระบุชื่อ',
                      memAddress: data['memAddress'] ?? '',
                      memImg: data['mem_img'] ?? '',
                      routeCode: data['routeCode'] ?? routeCode,
                      routeName: data['routeName'] ?? '',
                      vehicleId: data['vehicleId'] ?? '',
                      userId: data['userId'] ?? userId,
                      shipmentNumbers: shipmentList,
                      shippedAt: shippedTime,
                      updatedAt: data['updatedAt'] is Timestamp
                          ? (data['updatedAt'] as Timestamp).toDate()
                          : shippedTime,
                      latitude: (data['latitude'] as num?)?.toDouble(),
                      longitude: (data['longitude'] as num?)?.toDouble(),
                      status: itemStatus,
                      deliveryNote: data['deliveryNote'] ?? '',
                      deliveryPhotos: List<String>.from(data['deliveryPhotos'] ?? []),
                      dataType: data['dataType'],
                      scannedShipments: scannedMap,
                      originalDateKey: dateKey, // ✅ เก็บวันที่ต้นฉบับ
                    );
                    
                    allShippingItems.add(shippingItem);
                  }
                  
                } catch (e) {
                  print('❌ Error processing customer $docId: $e');
                  continue;
                }
              }
            } catch (e) {
              print('❌ Error scanning route $routeCode: $e');
              continue;
            }
          }
          
        } catch (e) {
          print('❌ Error scanning date $dateKey: $e');
          continue;
        }
      }
      
      allShippingItems.sort((a, b) => b.shippedAt.compareTo(a.shippedAt));
      
      print('🎯 Final result: ${allShippingItems.length} active shipping items (delivered items hidden)');
      
      return allShippingItems;
    } catch (e) {
      print('❌ Error fetching shipping items from Firebase: $e');
      return [];
    }
  }

  Future<bool> updateShippingItem(ShippingItem item, {String? originalDateKey}) async {
    try {
      print('🚀 Starting updateShippingItem...');
      
      // ล้าง cache เมื่ออัปเดตข้อมูล
      final now = DateTime.now();
      final dateKey = originalDateKey ?? '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final cacheKey = 'shipping_${item.userId}_$dateKey';
      DataCache.invalidateShippingCache(cacheKey);
      print('�️ Invalidated shipping cache for update');
      
      // ใช้วันที่ของข้อมูลต้นฉบับ หรือวันที่ปัจจุบันถ้าไม่ระบุ
      if (originalDateKey != null && originalDateKey.isNotEmpty) {
        print('📅 Using original data date: $dateKey');
      } else {
        print('📅 Using current date: $dateKey');
      }
      
      final docId = item.dataType != null 
          ? '${item.memCode}_${item.dataType}'
          : item.memCode;
      
      print('📋 Document path will be:');
      print('   Logistics/shipping/${item.userId}/$dateKey/${item.routeCode}/$docId');
      
      // ตรวจสอบว่า document มีอยู่หรือไม่
      final docRef = _firestore
          .collection('Logistics')
          .doc('shipping')
          .collection(item.userId)
          .doc(dateKey)
          .collection(item.routeCode)
          .doc(docId);
      
      final docSnapshot = await docRef.get();
      print('📄 Document exists: ${docSnapshot.exists}');
      if (docSnapshot.exists) {
        final data = docSnapshot.data();
        print('📊 Existing document data keys: ${data?.keys.toList()}');
      }
      
      print('📝 Attempting to save shipping item:');
      print('   - userId: ${item.userId}');
      print('   - dateKey: $dateKey');
      print('   - routeCode: ${item.routeCode}');
      print('   - docId: $docId');
      print('   - memCode: ${item.memCode}');
      print('   - status: ${item.status}');
      
      // ใช้ set กับ merge เพื่อให้สร้าง document ใหม่ได้หากไม่มีอยู่
      await docRef.set({
        'memCode': item.memCode,
        'memName': item.memName,
        'memAddress': item.memAddress,
        'memImg': item.memImg,
        'shipmentNumbers': item.shipmentNumbers,
        'dataType': item.dataType,
        'routeCode': item.routeCode,
        'userId': item.userId,
        'deliveryNote': item.deliveryNote,
        'deliveryPhotos': item.deliveryPhotos,
        'status': item.status,
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      print('✅ Shipping item saved successfully');
      
      // ✅ หากสถานะเป็น 'delivered' ให้บันทึกไปยัง delivered collection ด้วย
      if (item.status == 'delivered') {
        print('📦 Recording delivery to delivered collection...');
        
        // ใช้วันที่ปัจจุบัน (วันที่จัดส่งจริง) สำหรับ delivered collection
        final now = DateTime.now();
        final currentDateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        print('   - Delivered date (current): $currentDateKey');
        print('   - Original shipping date: $dateKey');
        
        try {
          await _firestore
              .collection('Logistics')
              .doc('delivered')
              .collection(currentDateKey) // ✅ ใช้วันที่ปัจจุบัน
              .doc(item.routeCode)
              .collection('customers')
              .doc(item.memCode)
              .set({
            'memCode': item.memCode,
            'memName': item.memName,
            'memAddress': item.memAddress,
            'deliveryNote': item.deliveryNote,
            'deliveryPhotos': item.deliveryPhotos,
            'status': 'delivered',
            'deliveredAt': FieldValue.serverTimestamp(),
            'routeCode': item.routeCode,
            'userId': item.userId,
            'dataType': item.dataType,
            'shipmentNumbers': item.shipmentNumbers,
            'originalDateKey': dateKey, // ✅ เก็บวันที่ต้นฉบับไว้อ้างอิง
          }, SetOptions(merge: true));
          
          print('✅ Delivered record created successfully at $currentDateKey');
        } catch (deliveryError) {
          print('⚠️ Failed to create delivered record: $deliveryError');
          // ไม่ block การบันทึกหลัก
        }
      }
      
      return true;
    } on FirebaseException catch (e) {
      print('🔥 Firebase Error in updateShippingItem:');
      print('   - Code: ${e.code}');
      print('   - Message: ${e.message}');
      print('   - Details: ${e.toString()}');
      return false;
    } catch (e) {
      print('❌ General Error updating shipping item:');
      print('   - Type: ${e.runtimeType}');
      print('   - Error: $e');
      print('   - Stack: ${StackTrace.current}');
      return false;
    }
  }

  Future<ShippingItem?> getShippingItem(String userId, String memCode, {String? routeCode}) async {
    try {
      final now = DateTime.now();
      
      for (int i = 0; i < 3; i++) {
        final date = now.subtract(Duration(days: i));
        final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        
        if (routeCode != null) {
          final doc = await _firestore
              .collection('Logistics')
              .doc('shipping')
              .collection(userId)
              .doc(dateKey)
              .collection(routeCode)
              .doc(memCode)
              .get();
              
          if (doc.exists) {
            final data = doc.data()!;
            return _createShippingItemFromData(data, memCode, userId, routeCode);
          }
        } else {
          final dayDocRef = _firestore
              .collection('Logistics')
              .doc('shipping')
              .collection(userId)
              .doc(dateKey);
          
          List<String> potentialRouteCodes;
          try {
            potentialRouteCodes = await _getSelectedRouteCodes(userId);
          } catch (e) {
            potentialRouteCodes = ['L1', 'L2', 'L3', 'L4', 'L5', 'L6', 'L7', 'L8', 'L9', 'L10'];
          }
          
          for (final detectedRouteCode in potentialRouteCodes) {
            try {
              final doc = await dayDocRef.collection(detectedRouteCode).doc(memCode).get();
              
              if (doc.exists) {
                final data = doc.data()!;
                return _createShippingItemFromData(data, memCode, userId, detectedRouteCode);
              }
            } catch (e) {
              continue;
            }
          }
        }
      }
      
      return null;
    } catch (e) {
      print('Error getting shipping item: $e');
      return null;
    }
  }

  ShippingItem _createShippingItemFromData(Map<String, dynamic> data, String memCode, String userId, String routeCode) {
    return ShippingItem(
      id: memCode,
      memCode: data['memCode'] ?? memCode,
      memName: data['memName'] ?? 'ไม่ระบุชื่อ',
      memAddress: data['memAddress'] ?? '',
      memImg: data['mem_img'] ?? '',
      routeCode: data['routeCode'] ?? routeCode,
      routeName: data['routeName'] ?? '',
      vehicleId: data['vehicleId'] ?? '',
      userId: data['userId'] ?? userId,
      shipmentNumbers: List<String>.from(data['shipmentNumbers'] ?? data['scannedShipments'] ?? []),
      shippedAt: data['scannedAt'] is Timestamp 
          ? (data['scannedAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      status: data['status'] ?? 'shipped',
      deliveryNote: data['deliveryNote'] ?? '',
      deliveryPhotos: List<String>.from(data['deliveryPhotos'] ?? []),
      dataType: data['dataType'],
      scannedShipments: Map<String, bool>.from(data['scannedShipments'] ?? {}),
    );
  }
}