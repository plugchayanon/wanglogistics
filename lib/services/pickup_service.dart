import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/pickup.dart';
import '../models/route.dart' as RouteModel;
import 'cloud_functions_service.dart';

class PickupService {
  static const String _baseUrl =
      'https://www.wangpharma.com/API/1061/pickup.php';
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get current date key for Firebase organization
  String getCurrentDataKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  // Sync pickup data using Cloud Functions (recommended)
  Future<Map<String, dynamic>> syncPickupDataWithCloudFunctions(
    String routeCode,
  ) async {
    try {
      print('Syncing pickup data via Cloud Functions for route: $routeCode');

      final result = await CloudFunctionsService.syncPickupData(routeCode);

      if (result['success'] == true) {
        print(
          'Cloud Functions sync completed successfully for route: $routeCode',
        );
        return {
          'success': true,
          'message': result['data']['message'] ?? 'Sync completed successfully',
          'routeCode': routeCode,
          'statistics': {
            'total': result['data']['total_pickups'] ?? 0,
            'added': result['data']['new_pickups'] ?? 0,
            'updated': result['data']['updated_pickups'] ?? 0,
            'unchanged': result['data']['unchanged_pickups'] ?? 0,
          },
          'cloudFunction': true,
        };
      } else {
        return {
          'success': false,
          'message': 'Cloud Functions sync failed: ${result['error']}',
          'routeCode': routeCode,
          'cloudFunction': true,
        };
      }
    } catch (e) {
      print('Error with Cloud Functions sync: $e');
      // Fallback to direct API call
      return await syncPickupData(routeCode);
    }
  }

  // Sync all routes using Cloud Functions
  Future<Map<String, dynamic>> syncAllRoutesWithCloudFunctions() async {
    try {
      print('Syncing all routes via Cloud Functions');

      final result = await CloudFunctionsService.syncAllPickupData();

      if (result['success'] == true) {
        final data = result['data'];
        print('Cloud Functions batch sync completed successfully');

        return {
          'success': true,
          'message': data['message'] ?? 'Batch sync completed successfully',
          'statistics': {
            'totalRoutes': data['total_routes'] ?? 0,
            'successfulRoutes': data['successful_routes'] ?? 0,
            'failedRoutes': data['failed_routes'] ?? 0,
            'totalNew': data['total_new_pickups'] ?? 0,
            'totalUpdated': data['total_updated_pickups'] ?? 0,
            'totalUnchanged': data['total_unchanged_pickups'] ?? 0,
          },
          'routeResults': data['route_results'] ?? [],
          'failedRoutes': data['failed_routes'] ?? [],
          'cloudFunction': true,
        };
      } else {
        return {
          'success': false,
          'message': 'Cloud Functions batch sync failed: ${result['error']}',
          'cloudFunction': true,
        };
      }
    } catch (e) {
      print('Error with Cloud Functions batch sync: $e');
      // Fallback to direct sync
      return await syncAllRoutes();
    }
  }

  // Get pickup sync status using Cloud Functions
  Future<Map<String, dynamic>> getPickupSyncStatusWithCloudFunctions(
    String routeCode,
  ) async {
    try {
      final result = await CloudFunctionsService.getPickupSyncStatus(routeCode);

      if (result['success'] == true) {
        return {'success': true, 'data': result['data'], 'cloudFunction': true};
      } else {
        return {
          'success': false,
          'error': result['error'],
          'cloudFunction': true,
        };
      }
    } catch (e) {
      print('Error getting sync status via Cloud Functions: $e');
      return {'success': false, 'error': e.toString(), 'cloudFunction': true};
    }
  }

  // Sync pickup data from API to Firestore (supporting both goods and invoices)
  Future<Map<String, dynamic>> syncPickupData(String routeCode) async {
    try {
      print('🔄 Syncing pickup data for route: $routeCode (with goods and invoices support)');

      // Fetch both goods and invoices data from API
      final bothData = await fetchBothGoodsAndInvoicesFromAPI(routeCode);
      final goodsData = bothData['goods'] ?? [];
      final invoicesData = bothData['invoices'] ?? [];

      if (goodsData.isEmpty && invoicesData.isEmpty) {
        return {
          'success': false,
          'message': 'No data found from API for both goods and invoices',
          'routeCode': routeCode,
        };
      }

      print('📊 Processing ${goodsData.length} goods and ${invoicesData.length} invoices');

      // Process goods data
      final goodsResult = await _processSingleDataType(routeCode, goodsData, 'goods');
      
      // Process invoices data
      final invoicesResult = await _processSingleDataType(routeCode, invoicesData, 'invoices');

      // Combine results
      final totalProcessed = (goodsResult['added'] ?? 0) + (goodsResult['updated'] ?? 0) + 
                           (invoicesResult['added'] ?? 0) + (invoicesResult['updated'] ?? 0);

      return {
        'success': true,
        'message': 'Sync completed successfully',
        'routeCode': routeCode,
        'total_processed': totalProcessed,
        'goods_statistics': {
          'added': goodsResult['added'] ?? 0,
          'updated': goodsResult['updated'] ?? 0,
          'unchanged': goodsResult['unchanged'] ?? 0,
        },
        'invoices_statistics': {
          'added': invoicesResult['added'] ?? 0,
          'updated': invoicesResult['updated'] ?? 0,
          'unchanged': invoicesResult['unchanged'] ?? 0,
        },
      };
    } catch (e) {
      print('❌ Error syncing pickup data: $e');
      return {
        'success': false,
        'message': 'Error syncing pickup data: $e',
        'routeCode': routeCode,
      };
    }
  }

  // Helper method to process a single data type (goods or invoices) with batch operations
  Future<Map<String, int>> _processSingleDataType(
    String routeCode, 
    List<dynamic> apiData, 
    String dataType
  ) async {
    try {
      if (apiData.isEmpty) {
        print('📭 No $dataType data to process for route: $routeCode');
        return {'added': 0, 'updated': 0, 'unchanged': 0};
      }

      // Group API data by mem_code first
      print('📊 Grouping $dataType API data by mem_code to merge shipments...');
      final groupedApiData = <String, Map<String, dynamic>>{};

      for (final apiRecord in apiData) {
        final memCode = apiRecord['mem_code']?.toString() ?? '';
        final shipmentNo = apiRecord['Shipment_No']?.toString() ?? '';

        if (memCode.isEmpty) {
          print('⚠️ Skipping record without mem_code');
          continue;
        }

        print(
          '🔍 Processing API record: $memCode with shipment: "$shipmentNo"',
        );

        if (groupedApiData.containsKey(memCode)) {
          // Customer already exists, append shipment number
          final existingRecord = groupedApiData[memCode]!;
          final existingShipmentNo =
              existingRecord['Shipment_No']?.toString() ?? '';

          if (existingShipmentNo.isNotEmpty &&
              shipmentNo.isNotEmpty &&
              !existingShipmentNo.contains(shipmentNo)) {
            existingRecord['Shipment_No'] = '$existingShipmentNo,$shipmentNo';
            print(
              '📦 Appended shipment for $memCode: ${existingRecord['Shipment_No']}',
            );
          }

          // Update other fields with latest values (but preserve merged Shipment_No)
          final mergedShipmentNo = existingRecord['Shipment_No']; // Store merged value
          existingRecord.addAll(apiRecord); // This overwrites Shipment_No!
          existingRecord['Shipment_No'] = mergedShipmentNo; // Restore merged value
        } else {
          // New customer
          groupedApiData[memCode] = Map<String, dynamic>.from(apiRecord);
          print('🆕 New customer: $memCode with shipment: "$shipmentNo"');
        }
      }

      print(
        '📊 Grouped ${apiData.length} API records into ${groupedApiData.length} unique customers',
      );

      // Get existing data from Firestore for comparison (from specific dataType collection)
      final existingData = await getPickupDataFromFirestoreByType(routeCode, dataType);

      int added = 0;
      int updated = 0;
      int unchanged = 0;

      // Note: ไม่ใช้ Batch Operations เพราะต้องตรวจสอบข้อมูลเดิมและ merge shipments
      // การใช้ batch จะทำให้ไม่สามารถอ่านข้อมูลเดิมเพื่อ merge ได้ระหว่างการ commit

      // Process each grouped pickup item
      for (final entry in groupedApiData.entries) {
        final pickupJson = entry.value;
        
        // Set invoice field based on dataType
        if (dataType == 'goods') {
          pickupJson['invoice'] = 0;
        } else if (dataType == 'invoices') {
          pickupJson['invoice'] = 1;
        }
        
        print('🔍 Processing grouped $dataType data for: ${entry.key}');
        print('   Final Shipment_No: "${pickupJson['Shipment_No']}"');

        final pickup = Pickup.fromJson(pickupJson);
        print('   Parsed Shipment_No: "${pickup.shipmentNo}" (invoice: ${pickup.invoice})');

        // Find existing record by mem_code
        Pickup? existingPickup;
        try {
          existingPickup = existingData.firstWhere(
            (existing) => existing.memCode == pickup.memCode,
          );
        } catch (e) {
          existingPickup = null;
        }

        if (existingPickup == null) {
          // New record - add to Firestore
          await addPickupToFirestore(routeCode, pickup);
          added++;
        } else if (pickup.hasChanged(existingPickup)) {
          // Existing record with changes - update
          print('🔍 Changes detected for ${pickup.memCode}:');
          print(
            '   Old lgSet: ${existingPickup.lgSet}, New lgSet: ${pickup.lgSet}',
          );
          print(
            '   Old lgBox: ${existingPickup.lgBox}, New lgBox: ${pickup.lgBox}',
          );
          print('   Old shipmentNo: "${existingPickup.shipmentNo}"');
          print('   New shipmentNo: "${pickup.shipmentNo}"');

          await updatePickupInFirestore(routeCode, pickup);
          updated++;
        } else {
          // No changes detected by hasChanged(), check shipmentNo separately
          final existingTrimmed = existingPickup.shipmentNo.trim();
          final newTrimmed = pickup.shipmentNo.trim();

          print('🔍 No field changes, checking shipmentNo:');
          print('   Existing (trimmed): "$existingTrimmed"');
          print('   New (trimmed): "$newTrimmed"');
          print('   Are equal: ${existingTrimmed == newTrimmed}');

          if (existingTrimmed != newTrimmed) {
            print('🔄 Force update for shipmentNo append: ${pickup.memCode}');
            print('   Existing: "${existingPickup.shipmentNo}"');
            print('   New: "${pickup.shipmentNo}"');
            await updatePickupInFirestore(routeCode, pickup);
            updated++;
          } else {
            unchanged++;
            print('⚫ Truly unchanged: ${pickup.memCode}');
          }
        }
      }

      print(
        '📊 Processed ${apiData.length} $dataType records: $added added, $updated updated, $unchanged unchanged',
      );

      return {
        'added': added,
        'updated': updated,
        'unchanged': unchanged,
      };
    } catch (e) {
      print('❌ Error processing $dataType data: $e');
      return {'added': 0, 'updated': 0, 'unchanged': 0};
    }
  }

  // Fetch pickup data from external API with optional invoice parameter
  Future<List<dynamic>> fetchPickupDataFromAPI(String routeCode, {int? invoice}) async {
    try {
      String url = '$_baseUrl?route=$routeCode';
      if (invoice != null) {
        url += '&invoice=$invoice';
      }
      print('Fetching from API: $url');

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List) {
          print('API returned ${data.length} pickup records for invoice=${invoice ?? 'default'}');
          return data;
        } else {
          print('API returned non-list data: ${data.runtimeType}');
          return [];
        }
      } else {
        print('API request failed with status: ${response.statusCode}');
        print('Response body: ${response.body}');
        return [];
      }
    } catch (e) {
      print('Error fetching from API: $e');
      return [];
    }
  }

  // Fetch both goods and invoices data from API
  Future<Map<String, List<dynamic>>> fetchBothGoodsAndInvoicesFromAPI(String routeCode) async {
    try {
      print('🔄 Fetching both goods and invoices for route: $routeCode');
      
      // Fetch goods (invoice=0)
      final goodsData = await fetchPickupDataFromAPI(routeCode, invoice: 0);
      print('📦 Fetched ${goodsData.length} goods records');

      // Fetch invoices (invoice=1)  
      final invoicesData = await fetchPickupDataFromAPI(routeCode, invoice: 1);
      print('📄 Fetched ${invoicesData.length} invoices records');

      return {
        'goods': goodsData,
        'invoices': invoicesData,
      };
    } catch (e) {
      print('❌ Error fetching both data types: $e');
      return {
        'goods': [],
        'invoices': [],
      };
    }
  }

  // Get pickup data from Firestore for a specific data type (goods or invoices)
  Future<List<Pickup>> getPickupDataFromFirestoreByType(String routeCode, String dataType) async {
    try {
      print('Fetching $dataType pickup data from Firestore for route: $routeCode');
      
      final dateKey = getCurrentDataKey();
      print('Using dateKey: $dateKey');

      final pickups = <Pickup>[];

      // Get data from the specific collection type
      final snapshot = await _firestore
          .collection('Logistics')
          .doc('pickup')
          .collection(dateKey)
          .doc(dataType) // 'goods' or 'invoices'
          .collection(routeCode)
          .get();

      print('Found ${snapshot.docs.length} $dataType records');
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          final pickup = Pickup.fromJson(data);
          pickups.add(pickup);
        } catch (e) {
          print('Error parsing $dataType pickup ${doc.id}: $e');
        }
      }

      print('Successfully parsed ${pickups.length} $dataType pickups');
      return pickups;
    } catch (e) {
      print('Error fetching $dataType pickup data from Firestore: $e');
      return [];
    }
  }

  // Get pickup data from Firestore (using new date-based structure with goods/invoices separation)
  Future<List<Pickup>> getPickupDataFromFirestore(String routeCode) async {
    try {
      print('Fetching pickup data from Firestore for route: $routeCode');
      
      final dateKey = getCurrentDataKey();
      print('Using dateKey: $dateKey');

      final allPickups = <Pickup>[];

      // Try new structure first: /Logistics/pickup/{dateKey}/goods/{routeCode}
      try {
        final goodsSnapshot = await _firestore
            .collection('Logistics')
            .doc('pickup')
            .collection(dateKey)
            .doc('goods')
            .collection(routeCode)
            .get();

        print('Found ${goodsSnapshot.docs.length} goods records in new structure');
        for (final doc in goodsSnapshot.docs) {
          try {
            final data = doc.data();
            data['memCode'] = doc.id; // Use document ID as memCode
            data['invoice'] = 0; // Ensure goods have invoice = 0
            final pickup = Pickup.fromFirestore(data);
            allPickups.add(pickup);
          } catch (e) {
            print('Error parsing goods pickup ${doc.id}: $e');
          }
        }
      } catch (e) {
        print('Error loading goods data: $e');
      }

      // Try new structure: /Logistics/pickup/{dateKey}/invoices/{routeCode}
      try {
        final invoicesSnapshot = await _firestore
            .collection('Logistics')
            .doc('pickup')
            .collection(dateKey)
            .doc('invoices')
            .collection(routeCode)
            .get();

        print('Found ${invoicesSnapshot.docs.length} invoices records in new structure');
        for (final doc in invoicesSnapshot.docs) {
          try {
            final data = doc.data();
            data['memCode'] = doc.id; // Use document ID as memCode
            data['invoice'] = 1; // Ensure invoices have invoice = 1
            final pickup = Pickup.fromFirestore(data);
            allPickups.add(pickup);
          } catch (e) {
            print('Error parsing invoices pickup ${doc.id}: $e');
          }
        }
      } catch (e) {
        print('Error loading invoices data: $e');
      }

      if (allPickups.isNotEmpty) {
        print('Found ${allPickups.length} total pickup records in new structure');
        print('  - Goods: ${allPickups.where((p) => p.invoice == 0).length}');
        print('  - Invoices: ${allPickups.where((p) => p.invoice == 1).length}');
        return allPickups;
      }

      // Fallback to old structure if new structure is empty
      print('New structure empty, trying old structure...');
      final oldStructureSnapshot = await _firestore
          .collection('Logistics')
          .doc('pickup')
          .collection('route')
          .doc(routeCode)
          .collection('customers')
          .get();

      final pickups = oldStructureSnapshot.docs.map((doc) {
        return Pickup.fromFirestore(doc.data());
      }).toList();

      print('Found ${pickups.length} pickup records in Firestore (old structure)');
      return pickups;
    } catch (e) {
      print('Error fetching pickup data from Firestore: $e');
      return [];
    }
  }

  // Add new pickup to Firestore (using new date-based structure with batch operations)
  Future<void> addPickupToFirestore(String routeCode, Pickup pickup) async {
    try {
      final dateKey = getCurrentDataKey();
      print('Adding pickup to new structure with dateKey: $dateKey');
      
      // Determine collection based on invoice type
      final collectionType = pickup.invoice == 1 ? 'invoices' : 'goods';
      print('Using collection type: $collectionType (invoice: ${pickup.invoice})');
      
      // โครงสร้างใหม่ที่เหมาะสม: Logistics/pickup/{dateKey}/{dataType}/{routeCode}/{memCode}
      final docRef = _firestore
          .collection('Logistics')
          .doc('pickup')
          .collection(dateKey)
          .doc(collectionType)
          .collection(routeCode)
          .doc(pickup.memCode);

      // Check if document already exists (due to multiple API records with same mem_code)
      final existingDoc = await docRef.get();

      if (existingDoc.exists) {
        print(
          '⚠️ Document ${pickup.memCode} already exists in $collectionType! Using append logic...',
        );
        // Use update logic instead of add
        await updatePickupInFirestore(routeCode, pickup);
      } else {
        // Truly new document
        final newData = pickup.toFirestore();
        newData['createdAt'] = FieldValue.serverTimestamp();
        newData['updatedAt'] = FieldValue.serverTimestamp();
        newData['routeCode'] = routeCode;
        newData['dateKey'] = dateKey;
        newData['dataType'] = collectionType;
        newData['invoice'] = pickup.invoice;
        newData['status'] = 'pending'; // สถานะเริ่มต้น

        await docRef.set(newData);
        print('✅ Added new pickup to $collectionType collection: ${pickup.memCode}');
      }
    } catch (e) {
      print('Error adding pickup to Firestore: $e');
      rethrow;
    }
  }

  // Update existing pickup in Firestore (using new date-based structure with goods/invoices separation)
  Future<void> updatePickupInFirestore(String routeCode, Pickup pickup) async {
    try {
      print('🔄 Starting updatePickupInFirestore for ${pickup.memCode}');
      print('🔄 Input pickup shipmentNo: "${pickup.shipmentNo}"');
      
      final dateKey = getCurrentDataKey();
      print('Using dateKey: $dateKey');

      // Determine collection based on invoice type
      final collectionType = pickup.invoice == 1 ? 'invoices' : 'goods';
      print('🔄 Using collection type: $collectionType (invoice: ${pickup.invoice})');

      final docRef = _firestore
          .collection('Logistics')
          .doc('pickup')
          .collection(dateKey)
          .doc(collectionType)
          .collection(routeCode)
          .doc(pickup.memCode);

      // ดึงข้อมูลเดิมก่อน
      final existingDoc = await docRef.get();

      if (existingDoc.exists) {
        final existingData = existingDoc.data()!;
        final existingShipmentNo =
            existingData['Shipment_No']?.toString() ?? '';
        final newShipmentNo = pickup.shipmentNo;

        print('📋 Before processing:');
        print('   Document exists: ${existingDoc.exists}');
        print('   Existing Shipment_No from Firestore: "$existingShipmentNo"');
        print('   New Shipment_No from pickup object: "$newShipmentNo"');

        // จัดการ shipmentNo แบบพิเศษ (append) ก่อน
        String finalShipmentNo = newShipmentNo;
        if (existingShipmentNo.isNotEmpty && newShipmentNo.isNotEmpty) {
          // แยก shipment numbers ที่มีอยู่
          final existingShipments = existingShipmentNo
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toSet();
          final newShipments = newShipmentNo
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toSet();

          // รวม shipments โดยไม่ให้ซ้ำ
          final allShipments = <String>{...existingShipments, ...newShipments};
          finalShipmentNo = allShipments.join(',');

          print('📦 Merged shipments for ${pickup.memCode}: $finalShipmentNo');
          print('📦 Existing: $existingShipmentNo');
          print('📦 New: $newShipmentNo');
        } else if (existingShipmentNo.isNotEmpty && newShipmentNo.isEmpty) {
          // ถ้าไม่มี shipment ใหม่ ให้เก็บค่าเดิม
          finalShipmentNo = existingShipmentNo;
        }

        // เตรียมข้อมูลสำหรับอัปเดต (ไม่รวม Shipment_No)
        final firestoreDataWithoutShipment = pickup
            .toFirestoreWithoutShipmentNo();

        print('🔧 Building updateData:');
        print('   finalShipmentNo to use: "$finalShipmentNo"');
        print(
          '   Data without shipment contains Shipment_No: ${firestoreDataWithoutShipment.containsKey('Shipment_No')}',
        );

        final updateData = <String, dynamic>{
          ...firestoreDataWithoutShipment, // ข้อมูลทั้งหมดยกเว้น Shipment_No
          'Shipment_No': finalShipmentNo, // ใส่ค่าที่ merge แล้ว
          'updatedAt': Timestamp.now(),
          'routeCode': routeCode, // เพิ่ม routeCode สำหรับ reference
          'dateKey': dateKey, // เพิ่ม dateKey สำหรับ reference
          'invoice': pickup.invoice, // Ensure invoice field is set
        };

        print(
          '🔄 Final updateData Shipment_No: "${updateData['Shipment_No']}"',
        );
        print('🔄 UpdateData keys: ${updateData.keys.toList()}');

        // Use set with merge instead of update to handle potential field conflicts
        print('🔄 Using set with merge: true');
        await docRef.set(updateData, SetOptions(merge: true));

        // ตรวจสอบผลลัพธ์หลัง update
        final updatedDoc = await docRef.get();
        if (updatedDoc.exists) {
          final finalData = updatedDoc.data()!;
          print(
            '✅ Verified Firestore Shipment_No: "${finalData['Shipment_No']}"',
          );
        }
      } else {
        // ถ้าไม่มีข้อมูลเดิม ให้สร้างใหม่
        final updateData = pickup.toFirestore();
        updateData['createdAt'] = Timestamp.now();
        updateData['updatedAt'] = Timestamp.now();
        updateData['routeCode'] = routeCode; // เพิ่ม routeCode สำหรับ reference
        updateData['dateKey'] = dateKey; // เพิ่ม dateKey สำหรับ reference
        updateData['invoice'] = pickup.invoice; // Ensure invoice field is set
        await docRef.set(updateData);
      }

      print('Updated pickup: ${pickup.memCode}');
    } catch (e) {
      print('Error updating pickup in Firestore: $e');
      rethrow;
    }
  }

  // Get all available routes from Firestore
  Future<List<RouteModel.Route>> getAvailableRoutes() async {
    try {
      print('Fetching available routes from Firestore');

      final routesDoc = await _firestore
          .collection('Logistics')
          .doc('routes')
          .get();

      if (!routesDoc.exists) {
        print('Routes document not found');
        return [];
      }

      final routesData = routesDoc.data() as Map<String, dynamic>;
      final routes = <RouteModel.Route>[];

      routesData.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          try {
            // Create a route from the data with the key as ms_code
            final routeData = Map<String, dynamic>.from(value);
            routeData['ms_code'] = key;
            final route = RouteModel.Route(
              msCode: key,
              msName: routeData['ms_name']?.toString() ?? '',
              createdAt: (routeData['createdAt'] as Timestamp?)?.toDate(),
              updatedAt: (routeData['updatedAt'] as Timestamp?)?.toDate(),
            );
            routes.add(route);
          } catch (e) {
            print('Error parsing route $key: $e');
          }
        }
      });

      print('Found ${routes.length} routes');
      return routes;
    } catch (e) {
      print('Error fetching routes: $e');
      return [];
    }
  }

  // Sync all routes
  Future<Map<String, dynamic>> syncAllRoutes() async {
    try {
      final routes = await getAvailableRoutes();
      if (routes.isEmpty) {
        return {'success': false, 'message': 'No routes found in Firestore'};
      }

      final results = <String, dynamic>{};
      int totalSuccessful = 0;
      int totalFailed = 0;

      for (final route in routes) {
        final result = await syncPickupData(route.msCode);
        results[route.msCode] = result;

        if (result['success'] == true) {
          totalSuccessful++;
        } else {
          totalFailed++;
        }
      }

      return {
        'success': true,
        'message': 'Batch sync completed',
        'summary': {
          'totalRoutes': routes.length,
          'successful': totalSuccessful,
          'failed': totalFailed,
        },
        'details': results,
      };
    } catch (e) {
      print('Error in batch sync: $e');
      return {'success': false, 'message': 'Batch sync error: $e'};
    }
  }

  // Sync pickup data from API to Firestore (Direct method)
  Future<Map<String, dynamic>> syncPickupDataDirectly(String routeCode) async {
    try {
      print('🚀 Starting direct sync for route: $routeCode');

      // Step 1: Fetch data from API
      final apiData = await fetchPickupDataFromAPI(routeCode);
      if (apiData.isEmpty) {
        return {
          'success': false,
          'message': 'No data received from API for route $routeCode',
        };
      }

      print('📥 Received ${apiData.length} records from API');

      // Step 2: Group API data by mem_code and merge shipment numbers
      final groupedData = <String, Map<String, dynamic>>{};

      for (final apiRecord in apiData) {
        if (apiRecord['mem_code'] == null ||
            apiRecord['mem_code'].toString().isEmpty) {
          print('⚠️ Skipping record without mem_code');
          continue;
        }

        final memCode = apiRecord['mem_code'].toString();
        final shipmentNo = apiRecord['Shipment_No']?.toString() ?? '';

        if (groupedData.containsKey(memCode)) {
          // Customer already exists, append shipment number
          final existingRecord = groupedData[memCode]!;
          final existingShipmentNo =
              existingRecord['Shipment_No']?.toString() ?? '';

          if (existingShipmentNo.isNotEmpty &&
              shipmentNo.isNotEmpty &&
              !existingShipmentNo.contains(shipmentNo)) {
            existingRecord['Shipment_No'] = '$existingShipmentNo,$shipmentNo';
            print(
              '📦 Appended shipment for $memCode: ${existingRecord['Shipment_No']}',
            );
          }

          // Update other fields if needed (use latest values - overwrite mode)
          // But preserve the merged Shipment_No
          final mergedShipmentNo = existingRecord['Shipment_No'];
          existingRecord['lg_set'] =
              apiRecord['lg_set'] ?? existingRecord['lg_set'] ?? 0;
          existingRecord['lg_box'] =
              apiRecord['lg_box'] ?? existingRecord['lg_box'] ?? 0;
          // Don't let other field updates overwrite our merged shipment
          existingRecord['Shipment_No'] = mergedShipmentNo;
        } else {
          // New customer, create record
          groupedData[memCode] = Map<String, dynamic>.from(apiRecord);
          print('🆕 New customer: $memCode with shipment: $shipmentNo');
        }
      }

      print(
        '📊 Grouped ${apiData.length} records into ${groupedData.length} unique customers',
      );

      // Step 3: Get existing data from Firestore
      final existingPickups = await getPickupDataFromFirestore(routeCode);
      final existingMap = <String, Pickup>{};
      for (final pickup in existingPickups) {
        existingMap[pickup.memCode] = pickup;
      }

      print('📂 Found ${existingPickups.length} existing records in Firestore');

      // Step 4: Process and save each grouped record
      int addedCount = 0;
      int updatedCount = 0;
      int unchangedCount = 0;
      final errors = <String>[];

      for (final entry in groupedData.entries) {
        try {
          final mergedRecord = entry.value;

          // Convert merged API data to Pickup model
          final pickup = Pickup.fromJson(mergedRecord);
          final existingPickup = existingMap[pickup.memCode];

          if (existingPickup == null) {
            // New record
            await addPickupToFirestore(routeCode, pickup);
            addedCount++;
            print(
              '➕ Added new record: ${pickup.memCode} with shipments: ${pickup.shipmentNo}',
            );
          } else {
            // Check if data has changed (ไม่รวม shipmentNo เพราะจัดการแยกใน updatePickupInFirestore)
            final hasChanged =
                existingPickup.lgSet != pickup.lgSet ||
                existingPickup.lgBox != pickup.lgBox ||
                existingPickup.memName != pickup.memName;

            // Check if shipmentNo is different for forced update
            final shipmentChanged =
                existingPickup.shipmentNo != pickup.shipmentNo;

            print('🔍 Direct sync check for ${pickup.memCode}:');
            print('   Data changed: $hasChanged');
            print('   Shipment changed: $shipmentChanged');
            print('   Existing shipment: "${existingPickup.shipmentNo}"');
            print('   New shipment: "${pickup.shipmentNo}"');

            if (hasChanged || shipmentChanged) {
              await updatePickupInFirestore(routeCode, pickup);
              updatedCount++;
              print(
                '🔄 Updated record: ${pickup.memCode} with shipments: ${pickup.shipmentNo}',
              );
            } else {
              unchangedCount++;
              print('⚫ Unchanged record: ${pickup.memCode}');
            }
          }
        } catch (e) {
          errors.add('Error processing ${entry.key}: $e');
          print('❌ Error processing record ${entry.key}: $e');
        }
      }

      final result = {
        'success': true,
        'message': 'Sync completed successfully',
        'statistics': {
          'total': apiData.length,
          'grouped': groupedData.length,
          'added': addedCount,
          'updated': updatedCount,
          'unchanged': unchangedCount,
          'errors': errors.length,
        },
        'errors': errors,
      };

      print('✅ Sync completed: ${result['statistics']}');
      return result;
    } catch (e) {
      print('💥 Critical error in syncPickupDataDirectly: $e');
      return {'success': false, 'message': 'Critical sync error: $e'};
    }
  }

  // Get pickup data by route for display
  Future<List<Pickup>> getPickupsByRoute(String routeCode) async {
    return await getPickupDataFromFirestore(routeCode);
  }

  // Search pickups by customer code
  Future<List<Pickup>> searchPickupsByCustomerCode(String customerCode) async {
    try {
      // Search across all route collections
      final routes = await getAvailableRoutes();
      final allPickups = <Pickup>[];

      for (final route in routes) {
        final pickups = await getPickupDataFromFirestore(route.msCode);
        final matchingPickups = pickups
            .where(
              (pickup) => pickup.memCode.toLowerCase().contains(
                customerCode.toLowerCase(),
              ),
            )
            .toList();
        allPickups.addAll(matchingPickups);
      }

      return allPickups;
    } catch (e) {
      print('Error searching pickups: $e');
      return [];
    }
  }

  // อัปเดตสถานะการขึ้นของใน Firestore (รองรับโครงสร้างใหม่)
  Future<void> updatePickupStatus(
    String routeCode, 
    String memCode, 
    String status, 
    {
      int? invoiceType,
      String? dateKey, // ✅ เพิ่ม parameter สำหรับระบุวันที่
    }
  ) async {
    try {
      print('🔄 Updating pickup status: $memCode -> $status (invoice: $invoiceType)');
      
      // ✅ ใช้ dateKey ที่ส่งมา หรือใช้วันที่ปัจจุบันถ้าไม่ระบุ
      final effectiveDateKey = dateKey ?? getCurrentDataKey();
      print('Using dateKey for status update: $effectiveDateKey ${dateKey != null ? "(from originalDateKey)" : "(current date)"}');
      
      // ถ้ามี invoiceType ให้อัปเดตใน collection ที่เหมาะสม
      if (invoiceType != null) {
        final collectionType = invoiceType == 1 ? 'invoices' : 'goods';
        
        final docRef = FirebaseFirestore.instance
            .collection('Logistics')
            .doc('pickup')
            .collection(effectiveDateKey) // ✅ ใช้ effectiveDateKey แทน dateKey
            .doc(collectionType)
            .collection(routeCode)
            .doc(memCode);
        
        await docRef.set({
          'status': status,
          'updatedAt': FieldValue.serverTimestamp(),
          'routeCode': routeCode,
          'dateKey': effectiveDateKey, // ✅ ใช้ effectiveDateKey
          'invoice': invoiceType,
        }, SetOptions(merge: true));
        
        print('✅ Pickup status updated in $collectionType collection for date: $effectiveDateKey');
      } else {
        // อัปเดตทั้งสอง collection ถ้าไม่ทราบประเภท
        final futures = <Future>[];
        
        for (final collectionType in ['goods', 'invoices']) {
          final docRef = FirebaseFirestore.instance
              .collection('Logistics')
              .doc('pickup')
              .collection(effectiveDateKey) // ✅ ใช้ effectiveDateKey แทน dateKey
              .doc(collectionType)
              .collection(routeCode)
              .doc(memCode);
          
          futures.add(docRef.set({
            'status': status,
            'updatedAt': FieldValue.serverTimestamp(),
            'routeCode': routeCode,
            'dateKey': effectiveDateKey, // ✅ ใช้ effectiveDateKey
            'invoice': collectionType == 'invoices' ? 1 : 0,
          }, SetOptions(merge: true)));
        }
        
        await Future.wait(futures);
        print('✅ Pickup status updated in both collections for date: $effectiveDateKey');
      }
    } catch (e) {
      print('❌ Error updating pickup status: $e');
      rethrow;
    }
  }

  // ดึงสถานะการขึ้นของจาก Firestore (รองรับโครงสร้างใหม่)
  Future<Map<String, String>> getPickupStatuses(String routeCode) async {
    try {
      final dateKey = getCurrentDataKey();
      print('Getting pickup statuses for route: $routeCode, dateKey: $dateKey');
      
      final statuses = <String, String>{};
      
      // Try new structure: get statuses from both goods and invoices
      try {
        // Get statuses from goods collection
        final goodsSnapshot = await FirebaseFirestore.instance
            .collection('Logistics')
            .doc('pickup')
            .collection(dateKey)
            .doc('goods')
            .collection(routeCode)
            .get();
        
        print('Found ${goodsSnapshot.docs.length} goods status records');
        for (final doc in goodsSnapshot.docs) {
          final data = doc.data();
          statuses[doc.id] = data['status'] ?? 'pending';
        }
        
        // Get statuses from invoices collection
        final invoicesSnapshot = await FirebaseFirestore.instance
            .collection('Logistics')
            .doc('pickup')
            .collection(dateKey)
            .doc('invoices')
            .collection(routeCode)
            .get();
        
        print('Found ${invoicesSnapshot.docs.length} invoices status records');
        for (final doc in invoicesSnapshot.docs) {
          final data = doc.data();
          statuses[doc.id] = data['status'] ?? 'pending';
        }
        
        if (statuses.isNotEmpty) {
          print('Found ${statuses.length} total status records in new structure');
          return statuses;
        }
      } catch (e) {
        print('Error loading from new structure: $e');
      }
      
      // Fallback to old structure if new structure is empty
      print('No statuses in new structure, trying old structure...');
      final oldStructureSnapshot = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('pickup')
          .collection('route')
          .doc(routeCode)
          .collection('customers')
          .get();
      
      for (final doc in oldStructureSnapshot.docs) {
        final data = doc.data();
        statuses[doc.id] = data['status'] ?? 'pending';
      }
      
      print('Found ${statuses.length} pickup statuses (old structure)');
      return statuses;
    } catch (e) {
      print('❌ Error getting pickup statuses: $e');
      return {};
    }
  }
}
