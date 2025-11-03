import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../pickup/qr_scanner_widgets.dart'; // This now exports from screens/qr/
import '../../services/pickup_service.dart';
import '../../services/vehicle_selection_service.dart';
import '../../services/timeline_service.dart';
import '../../models/pickup.dart';
import '../../models/shipping_item.dart';
import '../../models/member.dart';
import '../../utils/ui_utils.dart';
import '../../utils/data_cache.dart';
import '../../utils/design_system.dart';

class PickupTab extends StatefulWidget {
  final Member member;

  const PickupTab({super.key, required this.member});

  @override
  State<PickupTab> createState() => _PickupTabState();
}

class _PickupTabState extends State<PickupTab> {
  final PickupService _pickupService = PickupService();
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  final TimelineService _timelineService = TimelineService();

  List<Pickup> _pickupData = [];
  List<Pickup> _goodsPickups = []; // ข้อมูลลังสินค้า (invoice = 0)
  List<Pickup> _invoicesPickups = []; // ข้อมูลใบวางบิล (invoice = 1)
  
  // ข้อมูลแยกตามเส้นทาง
  Map<String, List<Pickup>> _routeGoodsPickups = {}; // ลังสินค้าแยกตามเส้นทาง
  Map<String, List<Pickup>> _routeInvoicesPickups = {}; // ใบวางบิลแยกตามเส้นทาง
  Map<String, String> _routeNames = {}; // route code -> route name mapping
  List<String> _allRouteCodes = []; // ลำดับเส้นทางทั้งหมด
  String? _selectedRoute;
  String? _selectedRouteCode;
  String? _selectedVehicle;
  bool _isLoading = true;
  bool _isSaving = false;
  String _statusMessage = '';
  
  // ✅ ป้องกันการทำงานหลัง dispose
  bool _isDisposed = false;
  
  // Tab management
  int _selectedTabIndex = 0; // 0 = ลังสินค้า, 1 = ใบวางบิล

  // QR Scanning states
  Map<String, bool> _scannedItems = {}; // shipmentNo -> isScanned
  Set<String> _savedShipments = {}; // shipmentNo ที่บันทึกลงระบบแล้ว

  // Search controller
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  // Hardware scanner support
  String _scannerBuffer = '';
  Timer? _scannerTimer;
  
  // Performance optimization caches
  Map<String, List<String>> _shippedDataCache = {};

  // Helper function to split shipment numbers
  List<String> _splitShipmentNumbers(String shipmentNo) {
    if (shipmentNo.trim().isEmpty) {
      return [];
    }
    
    if (shipmentNo.contains(',')) {
      return shipmentNo
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    
    // ตรวจสอบว่า shipmentNo ไม่เป็นค่าว่าง
    final trimmed = shipmentNo.trim();
    return trimmed.isNotEmpty ? [trimmed] : [];
  }
  
  // ตรวจสอบว่าเส้นทางปัจจุบันเป็นเส้นทางหลักหรือรอง
  Future<bool> _isMainRoute() async {
    try {
      final userId = widget.member.id;
      final mainRouteCode = await _selectionService.getSelectedRouteCode(userId);
      
      // เงื่อนไขพิเศษ: เส้นทาง L1-1 (อ.หาดใหญ่) ให้ทำงานเหมือนเส้นทางรองแม้จะเป็นเส้นทางหลัก
      if (_selectedRouteCode == 'L1-1') {
        print('🎯 Special route L1-1 (อ.หาดใหญ่): treating as sub-route (partial scanning allowed)');
        return false; // ทำงานเหมือนเส้นทางรอง (ไม่ต้องสแกนทั้งหมด)
      }
      
      // เปรียบเทียบกับ route code ปัจจุบัน
      final isMainRoute = _selectedRouteCode == mainRouteCode;
      print('🔍 Route check: current=$_selectedRouteCode, main=$mainRouteCode, isMainRoute=$isMainRoute');
      return isMainRoute;
    } catch (e) {
      print('❌ Error checking if main route: $e');
      // ถ้าเกิดข้อผิดพลาด ให้ถือว่าเป็นเส้นทางหลัก (เข้มงวดกว่า)
      return true;
    }
  }

  // ดึงชื่อเส้นทางจาก route code
  String _getRouteNameFromCode(String routeCode) {
    // ถ้าเป็น route code หลักที่เลือกไว้
    if (routeCode == _selectedRouteCode) {
      return _selectedRoute ?? routeCode;
    }
    
    // fallback: ใช้ route code เป็นชื่อ
    return routeCode;
  }

  @override
  void initState() {
    super.initState();
    
    // เพิ่ม listener สำหรับการเปลี่ยนแปลงของ VehicleSelectionService
    VehicleSelectionService.addChangeListener(_onSelectionChanged);
    
    _loadRouteAndPickupData();
    
    // เพิ่มการล้าง cache หมดอายุอัตโนมัติ
    Timer.periodic(Duration(minutes: 2), (timer) {
      if (mounted) {
        DataCache.cleanExpiredCache();
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    // ✅ ตั้งค่า flag เพื่อป้องกันการทำงานหลัง dispose
    _isDisposed = true;
    
    // ลบ listener
    VehicleSelectionService.removeChangeListener(_onSelectionChanged);
    
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scannerTimer?.cancel();
    _clearCaches();
    // ล้าง DataCache ทั้งหมดเมื่อ widget ถูก dispose
    DataCache.clearAllCache();
    super.dispose();
  }

  // จัดการเมื่อมีการเปลี่ยนแปลงจาก VehicleSelectionService
  void _onSelectionChanged() {
    if (mounted && !_isDisposed) {
      print('🔄 VehicleSelection changed - refreshing Pickup tab data...');
      
      // ล้าง cache และรีเฟรชข้อมูล
      _clearCaches();
      DataCache.clearAllCache();
      _loadRouteAndPickupData();
      
      // แสดง notification ให้ผู้ใช้ทราบ
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ อัปเดตข้อมูลเส้นทาง Pickup แล้ว'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
  
  // ล้าง cache ทั้งหมด และ validate ข้อมูล
  void _clearCaches() {
    _shippedDataCache.clear();
    
    // ล้างข้อมูลการสแกนที่ไม่ถูกต้อง
    _validateAndCleanScannedData();
  }
  
  // ตรวจสอบและทำความสะอาดข้อมูลการสแกนที่ไม่ถูกต้อง (เพิ่มการตรวจสอบ uniqueness)
  void _validateAndCleanScannedData() {
    print('🧹 Validating and cleaning scanned data...');
    
    // สร้างรายการ shipment ที่ถูกต้อง
    final validShipmentNumbers = <String>{};
    final duplicateShipments = <String>[];
    
    for (final pickup in _pickupData) {
      final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
      for (final shipment in shipmentNumbers) {
        final cleanShipment = shipment.trim();
        if (cleanShipment.isNotEmpty) {
          if (validShipmentNumbers.contains(cleanShipment)) {
            duplicateShipments.add(cleanShipment);
            print('⚠️ Duplicate shipment found: $cleanShipment');
          } else {
            validShipmentNumbers.add(cleanShipment);
          }
        }
      }
    }
    
    // รายงานสถิติ shipment
    print('📊 Shipment Statistics:');
    print('   - Total valid shipments: ${validShipmentNumbers.length}');
    print('   - Duplicate shipments: ${duplicateShipments.length}');
    if (duplicateShipments.isNotEmpty) {
      print('   - Duplicates: ${duplicateShipments.join(", ")}');
    }
    
    // ✅ ล้างข้อมูลการสแกนที่ไม่ถูกต้องหรือล้าสมัย (แต่คงไว้สำหรับ shipment ใหม่)
    final invalidScannedItems = <String>[];
    final obsoleteScannedItems = <String>[]; // shipment ที่เคยมีแต่ตอนนี้ไม่มีในข้อมูลแล้ว
    
    print('🔍 Validating scanned items against current data...');
    print('   - Current _scannedItems: ${_scannedItems.keys.toList()}');
    print('   - Valid shipment numbers: ${validShipmentNumbers.take(10).toList()}${validShipmentNumbers.length > 10 ? "..." : ""}');
    
    for (final shipmentNo in _scannedItems.keys.toList()) {
      if (!validShipmentNumbers.contains(shipmentNo)) {
        // ✅ ตรวจสอบว่า shipment นี้เป็น shipment เก่าที่ไม่มีในข้อมูลปัจจุบันหรือไม่
        final wasValidBefore = shipmentNo.trim().isNotEmpty && RegExp(r'^\d+').hasMatch(shipmentNo);
        
        if (wasValidBefore) {
          obsoleteScannedItems.add(shipmentNo);
          print('🗑️ Removing obsolete scanned shipment (no longer in data): $shipmentNo');
        } else {
          invalidScannedItems.add(shipmentNo);
          print('⚠️ Removing invalid scanned shipment (bad format): $shipmentNo');
        }
        
        _scannedItems.remove(shipmentNo);
      } else {
        print('✅ Keeping valid scanned shipment: $shipmentNo');
      }
    }
    
    // ล้างข้อมูล saved shipments ที่ไม่ถูกต้องหรือล้าสมัย
    final invalidSavedItems = <String>[];
    final obsoleteSavedItems = <String>[];
    
    for (final shipmentNo in _savedShipments.toList()) {
      if (!validShipmentNumbers.contains(shipmentNo)) {
        // ตรวจสอบว่า shipment นี้เป็น shipment เก่าที่ไม่มีในข้อมูลปัจจุบันหรือไม่
        final wasValidBefore = shipmentNo.trim().isNotEmpty && RegExp(r'^\d+').hasMatch(shipmentNo);
        
        if (wasValidBefore) {
          obsoleteSavedItems.add(shipmentNo);
          print('🗑️ Removing obsolete saved shipment: $shipmentNo');
        } else {
          invalidSavedItems.add(shipmentNo);
          print('⚠️ Removing invalid saved shipment: $shipmentNo');
        }
        
        _savedShipments.remove(shipmentNo);
      }
    }
    
    if (invalidScannedItems.isNotEmpty || invalidSavedItems.isNotEmpty || 
        obsoleteScannedItems.isNotEmpty || obsoleteSavedItems.isNotEmpty) {
      print('🗑️ Cleaned invalid/obsolete data:');
      print('   - Invalid scanned items: ${invalidScannedItems.join(", ")}');
      print('   - Invalid saved items: ${invalidSavedItems.join(", ")}');
      print('   - Obsolete scanned items: ${obsoleteScannedItems.join(", ")}');
      print('   - Obsolete saved items: ${obsoleteSavedItems.join(", ")}');
      
      // บันทึกข้อมูลที่ถูกต้องกลับไป
      _saveScannedDataToStorage();
    }
    
    // ✅ เพิ่มการตรวจสอบ shipment ใหม่ที่อาจถูก mark ผิดพลาด
    print('🔍 Checking for new shipments that might be incorrectly marked as scanned...');
    final potentialNewShipments = <String>[];
    
    for (final pickup in _pickupData) {
      final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
      for (final shipmentNo in shipmentNumbers) {
        final cleanShipment = shipmentNo.trim();
        if (cleanShipment.isNotEmpty && _scannedItems[cleanShipment] == true) {
          // ถ้า shipment นี้ถูก mark ว่าสแกนแล้ว แต่ไม่ได้อยู่ใน saved
          // อาจเป็น shipment ใหม่ที่ถูก mark ผิดพลาด
          if (!_savedShipments.contains(cleanShipment)) {
            potentialNewShipments.add(cleanShipment);
          }
        }
      }
    }
    
    print('🆕 Found ${potentialNewShipments.length} potential new shipments marked as scanned');
    if (potentialNewShipments.isNotEmpty) {
      print('   - List: ${potentialNewShipments.take(5).join(", ")}${potentialNewShipments.length > 5 ? "..." : ""}');
    }
    
    print('✅ Data validation completed');
  }

  // ฟังก์ชันจัดการ SharedPreferences สำหรับข้อมูลการสแกน
  String _getScannedItemsKey() {
    return 'scanned_items_${widget.member.id}_${_selectedRouteCode ?? "default"}';
  }

  String _getSavedShipmentsKey() {
    return 'saved_shipments_${widget.member.id}_${_selectedRouteCode ?? "default"}';
  }

  // โหลดข้อมูลการสแกนจาก SharedPreferences (ปรับปรุงให้ตรวจสอบความถูกต้อง)
  Future<void> _loadScannedDataFromStorage() async {
    try {
      print('📖 Starting SharedPreferences load with timeout...');
      
      final prefs = await SharedPreferences.getInstance()
          .timeout(Duration(seconds: 3));
      final scannedItemsKey = _getScannedItemsKey();
      final savedShipmentsKey = _getSavedShipmentsKey();
      
      print('🔍 Loading scanned data from storage...');
      print('   - Key for scanned items: $scannedItemsKey');
      print('   - Key for saved shipments: $savedShipmentsKey');
      
      // โหลดข้อมูลการสแกน
      final scannedItemsJson = prefs.getString(scannedItemsKey) ?? '{}';
      final Map<String, bool> scannedItemsData = {};
      try {
        if (scannedItemsJson.isNotEmpty && scannedItemsJson != '{}') {
          final decoded = scannedItemsJson.split(',');
          for (final item in decoded) {
            final trimmedItem = item.trim();
            if (trimmedItem.isNotEmpty) {
              // ✅ ตรวจสอบว่า shipment นี้มีอยู่ในข้อมูล pickup ปัจจุบันหรือไม่ (ทุกเส้นทาง)
              final isValidShipment = _pickupData.any((pickup) {
                final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
                return shipmentNumbers.contains(trimmedItem);
              });
              
              if (isValidShipment) {
                // ✅ ตรวจสอบว่า shipment นี้เคยถูกบันทึกลงระบบแล้วหรือไม่
                // หาก shipment อยู่ใน _savedShipments แสดงว่าเคยสแกนและบันทึกแล้ว
                final wasAlreadySaved = _savedShipments.contains(trimmedItem);
                
                if (wasAlreadySaved) {
                  // shipment นี้เคยบันทึกแล้ว ไม่ควรแสดงเป็น scanned ใน cache ใหม่
                  print('🔒 Shipment was already saved, not marking as scanned in cache: $trimmedItem');
                } else {
                  // shipment ที่ยังไม่ได้บันทึก และมีใน cache = เคยสแกนจริง
                  scannedItemsData[trimmedItem] = true;
                  print('✅ Valid scanned shipment (not yet saved): $trimmedItem');
                }
              } else {
                // ✅ shipment ไม่มีในข้อมูลปัจจุบัน - เป็น shipment เก่าที่ถูกลบออก
                print('🗑️ Removing obsolete cached scanned shipment: $trimmedItem');
              }
            }
          }
        }
      } catch (e) {
        print('⚠️ Error parsing scanned items: $e');
      }
      
      // โหลดข้อมูลที่บันทึกแล้ว
      final savedShipmentsJson = prefs.getString(savedShipmentsKey) ?? '';
      final Set<String> savedShipmentsData = {};
      try {
        if (savedShipmentsJson.isNotEmpty) {
          final savedItems = savedShipmentsJson.split(',').where((s) => s.trim().isNotEmpty);
          for (final item in savedItems) {
            final trimmedItem = item.trim();
            // ✅ แก้ไขการตรวจสอบ - ตรวจสอบว่า shipment นี้มีอยู่ในข้อมูลปัจจุบันหรือไม่ (ทุกเส้นทาง)
            final isValidShipment = _pickupData.any((pickup) {
              final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
              return shipmentNumbers.contains(trimmedItem);
            });
            
            if (isValidShipment) {
              savedShipmentsData.add(trimmedItem);
              print('✅ Valid saved shipment found in current data: $trimmedItem');
            } else {
              // ✅ shipment ไม่มีในข้อมูลปัจจุบัน - อาจเป็น shipment เก่าหรือถูกลบออก
              // ยังคงเก็บไว้ในกรณีที่เป็น cross-route data ที่ยังใช้ได้
              savedShipmentsData.add(trimmedItem);
              print('🔍 Keeping saved shipment (may be cross-route or legacy): $trimmedItem');
            }
          }
        }
      } catch (e) {
        print('⚠️ Error parsing saved shipments: $e');
      }
      
      if (mounted) {
        setState(() {
          _scannedItems = scannedItemsData;
          _savedShipments = savedShipmentsData;
        });
      }
      
      print('✅ Loaded from storage (validated):');
      print('   - Scanned items: ${_scannedItems.length} items');
      print('   - Saved shipments: ${_savedShipments.length} items');
      print('   - Scanned list: ${_scannedItems.keys.toList()}');
      print('   - Saved list: ${_savedShipments.toList()}');
      
      // บันทึกข้อมูลที่ถูกต้องกลับไปยัง storage
      await _saveScannedDataToStorage();
      
    } catch (e) {
      print('❌ Error loading scanned data from storage: $e');
    }
  }

  // บันทึกข้อมูลการสแกนลง SharedPreferences
  Future<void> _saveScannedDataToStorage() async {
    // ✅ ตรวจสอบว่า widget ถูก dispose แล้วหรือไม่
    if (_isDisposed) {
      print('⚠️ Widget disposed, skipping save to storage');
      return;
    }
    
    try {
      print('💾 Starting SharedPreferences save...');
      
      final prefs = await SharedPreferences.getInstance();
      final scannedItemsKey = _getScannedItemsKey();
      final savedShipmentsKey = _getSavedShipmentsKey();
      
      // แปลง Map เป็น String เพื่อเก็บ
      final scannedItemsList = _scannedItems.entries
          .where((e) => e.value == true)
          .map((e) => e.key)
          .join(',');
      
      final savedShipmentsList = _savedShipments.join(',');
      
      print('💾 Data to save:');
      print('   - Scanned items: $scannedItemsList');
      print('   - Saved shipments: $savedShipmentsList');
      
      // บันทึกลง SharedPreferences พร้อม timeout สำหรับแต่ละการเขียน
      await Future.wait([
        prefs.setString(scannedItemsKey, scannedItemsList),
        prefs.setString(savedShipmentsKey, savedShipmentsList),
      ]).timeout(Duration(seconds: 3));
      
      print('✅ SharedPreferences save completed successfully');
      
    } catch (e) {
      print('❌ Error saving scanned data to storage: $e');
      // Re-throw เพื่อให้ caller จัดการ
      rethrow;
    }
  }

  // ลบข้อมูลการสแกนจาก SharedPreferences และรีเฟรชข้อมูล
  Future<void> _clearScannedDataFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scannedItemsKey = _getScannedItemsKey();
      final savedShipmentsKey = _getSavedShipmentsKey();
      
      await prefs.remove(scannedItemsKey);
      await prefs.remove(savedShipmentsKey);
      
      // ล้างข้อมูลใน memory
      setState(() {
        _scannedItems.clear();
        _savedShipments.clear();
      });
      
      print('🗑️ Cleared scanned data from storage and memory');
      
      // ✅ ล้าง cache ทั้งหมดก่อนรีเฟรช
      print('🗑️ Clearing all caches before refresh...');
      DataCache.clearAllCache();
      _clearCaches();
      
      // รีเฟรชข้อมูลใหม่ (forceRefresh = true)
      print('🔄 Reloading fresh data from Firebase...');
      await _loadRouteAndPickupData(forceRefresh: true);
      
    } catch (e) {
      print('❌ Error clearing scanned data from storage: $e');
    }
  }

  // Check GPS and get current location

  // Build Save Button Widget
  Widget _buildSaveButton(List<Map<String, dynamic>> allShipments) {
    // ตรวจสอบเงื่อนไขการบันทึกตามประเภทเส้นทาง
    return FutureBuilder<bool>(
      future: _isMainRoute(),
      builder: (context, snapshot) {
        // ตรวจสอบสถานะของ Future
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 50,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        
        if (snapshot.hasError) {
          return Container(
            height: 50,
            child: Center(
              child: Text('Error: ${snapshot.error}'),
            ),
          );
        }
        
        // ตรวจสอบว่าได้ค่าจาก Future หรือไม่
        // final isMainRoute = snapshot.data ?? true; // ค่านี้ไม่ได้ใช้ในปัจจุบัน
        
        // กำหนดเงื่อนไขการบันทึก
        bool canSave;
        String buttonText;
        
        // ตรวจสอบว่ามีการสแกนในเส้นทางใดบ้าง
        final scannedMainRouteCustomers = <String>{};
        final scannedSubRouteCustomers = <String>{};
        
        for (final shipmentData in allShipments) {
          final pickup = shipmentData['pickup'] as Pickup;
          final isFullyScanned = shipmentData['isFullyScanned'] as bool; // เปลี่ยนจาก isScanned
          
          if (isFullyScanned) { // ตรวจสอบว่าสแกนครบทุก shipment แล้ว
            // ตรวจสอบในเส้นทางหลัก
            final currentRouteData = _selectedTabIndex == 0 ? _routeGoodsPickups : _routeInvoicesPickups;
            if (currentRouteData[_selectedRouteCode]?.any((p) => p.memCode == pickup.memCode) == true) {
              scannedMainRouteCustomers.add(pickup.memCode);
            }
            
            // ตรวจสอบในเส้นทางรอง
            for (final routeCode in _allRouteCodes) {
              if (routeCode != _selectedRouteCode && 
                  currentRouteData[routeCode]?.any((p) => p.memCode == pickup.memCode) == true) {
                scannedSubRouteCustomers.add(pickup.memCode);
                break;
              }
            }
          }
        }
        
        print('🔍 Scanned analysis:');
        print('   - Main route customers scanned: ${scannedMainRouteCustomers.length}');
        print('   - Sub route customers scanned: ${scannedSubRouteCustomers.length}');
        
        // นับจำนวนลูกค้าทั้งหมดในเส้นทางหลักจากข้อมูลที่แสดงจริงใน UI
        int totalMainRouteCustomers = 0;
        for (final shipmentData in allShipments) {
          final pickup = shipmentData['pickup'] as Pickup;
          // ตรวจสอบว่าเป็นลูกค้าในเส้นทางหลักหรือไม่
          final currentRouteData = _selectedTabIndex == 0 ? _routeGoodsPickups : _routeInvoicesPickups;
          if (currentRouteData[_selectedRouteCode]?.any((p) => p.memCode == pickup.memCode) == true) {
            totalMainRouteCustomers++;
            break; // นับแค่ครั้งเดียวต่อลูกค้า
          }
        }
        
        // นับจำนวนลูกค้าที่ไม่ซ้ำในเส้นทางหลัก
        final mainRouteCustomerCodes = <String>{};
        for (final shipmentData in allShipments) {
          final pickup = shipmentData['pickup'] as Pickup;
          final currentRouteData = _selectedTabIndex == 0 ? _routeGoodsPickups : _routeInvoicesPickups;
          if (currentRouteData[_selectedRouteCode]?.any((p) => p.memCode == pickup.memCode) == true) {
            mainRouteCustomerCodes.add(pickup.memCode);
          }
        }
        totalMainRouteCustomers = mainRouteCustomerCodes.length;
        
        // ตรวจสอบเงื่อนไขตามกรณีต่างๆ
        if (scannedMainRouteCustomers.isNotEmpty && scannedSubRouteCustomers.isEmpty) {
          // กรณีที่ 1: สแกนเฉพาะเส้นทางหลัก
          print('📋 Case 1: Main route only');
          canSave = scannedMainRouteCustomers.length == totalMainRouteCustomers;
          buttonText = canSave 
              ? 'บันทึกข้อมูลเส้นทางหลัก (${scannedMainRouteCustomers.length}/${totalMainRouteCustomers} ร้าน)'
              : 'เส้นทางหลัก: ต้องสแกนครบทุกร้าน (${scannedMainRouteCustomers.length}/${totalMainRouteCustomers})';
          
        } else if (scannedMainRouteCustomers.isNotEmpty && scannedSubRouteCustomers.isNotEmpty) {
          // กรณีที่ 2: มีการสแกนทั้งเส้นทางหลักและรอง
          print('📋 Case 2: Both main and sub routes');
          final mainRouteComplete = scannedMainRouteCustomers.length == totalMainRouteCustomers;
          canSave = mainRouteComplete; // เส้นทางหลักต้องครบ + เส้นทางรองต้องสแกนครบทุก shipment ของร้านที่สแกน
          buttonText = canSave 
              ? 'บันทึกข้อมูลทั้งสองเส้นทาง'
              : 'ต้องสแกนครบเส้นทางหลัก + ครบทุก shipment ของร้านที่สแกนในเส้นทางรอง';

        } else if (scannedMainRouteCustomers.isEmpty && scannedSubRouteCustomers.isNotEmpty) {
          // กรณีที่ 3: สแกนเฉพาะเส้นทางรอง
          print('📋 Case 3: Sub route only');
          canSave = true; // สแกนครบทุก shipment ของร้านที่สแกนในเส้นทางรอง (ตรวจสอบใน customerProgress)
          buttonText = 'บันทึกข้อมูลเส้นทางรอง (${scannedSubRouteCustomers.length} ร้าน)';
          
        } else {
          // ยังไม่ได้สแกนอะไรเลย
          canSave = false;
          buttonText = 'กรุณาสแกน QR Code ก่อน';
        }

        // Count scanned shipments by customer (เฉพาะที่สแกนแล้วเท่านั้น)
        final customerProgress = <String, Map<String, dynamic>>{};

        print('🔍 Creating customerProgress from allShipments (scanned only)...');
        print('📦 Total allShipments (scanned only): ${allShipments.length}');

        for (final shipmentData in allShipments) {
          final pickup = shipmentData['pickup'] as Pickup;
          
          // 🎯 เนื่องจาก allShipments มีเฉพาะ shipment ที่สแกนแล้ว isScanned จะเป็น true เสมอ
          print('📋 Processing scanned shipment for customer: ${pickup.memCode}');

          if (!customerProgress.containsKey(pickup.memCode)) {
            customerProgress[pickup.memCode] = {
              'pickup': pickup,
              'total': 0,
              'scanned': 0,
              'canSave': false,
            };
            print('➕ Created new customer progress for: ${pickup.memCode}');
          }

          customerProgress[pickup.memCode]!['total']++;
          customerProgress[pickup.memCode]!['scanned']++; // เนื่องจากเป็น shipment ที่สแกนแล้วทั้งหมด
        }
        
        print('📊 Final customerProgress (scanned shipments only): ${customerProgress.length} customers');
        for (final entry in customerProgress.entries) {
          print('👤 Customer ${entry.key}: ${entry.value['scanned']}/${entry.value['total']} scanned');
        }

        // Mark customers as savable based on route type and scanning progress
        final savableCustomers = <String>[];
        if (canSave) {
          for (final entry in customerProgress.entries) {
            final data = entry.value;
            final pickup = data['pickup'] as Pickup;
            bool customerCanSave = false;
            
            // ตรวจสอบว่าลูกค้านี้อยู่ในเส้นทางไหน
            bool isMainRouteCustomer = false;
            bool isSubRouteCustomer = false;
            
            final currentRouteData = _selectedTabIndex == 0 ? _routeGoodsPickups : _routeInvoicesPickups;
            
            // ตรวจสอบในเส้นทางหลัก
            if (currentRouteData[_selectedRouteCode]?.any((p) => p.memCode == pickup.memCode) == true) {
              isMainRouteCustomer = true;
            }
            
            // ตรวจสอบในเส้นทางรอง
            for (final routeCode in _allRouteCodes) {
              if (routeCode != _selectedRouteCode && 
                  currentRouteData[routeCode]?.any((p) => p.memCode == pickup.memCode) == true) {
                isSubRouteCustomer = true;
                break;
              }
            }
            
            if (scannedMainRouteCustomers.isNotEmpty && scannedSubRouteCustomers.isEmpty) {
              // กรณีที่ 1: เส้นทางหลักเท่านั้น - ต้องสแกนครบทุก shipment
              if (isMainRouteCustomer) {
                customerCanSave = data['scanned'] == data['total'] && data['total'] > 0;
              }
              
            } else if (scannedMainRouteCustomers.isNotEmpty && scannedSubRouteCustomers.isNotEmpty) {
              // กรณีที่ 2: ทั้งเส้นทางหลักและรอง
              if (isMainRouteCustomer) {
                // เส้นทางหลัก: ต้องสแกนครบทุก shipment
                customerCanSave = data['scanned'] == data['total'] && data['total'] > 0;
              } else if (isSubRouteCustomer) {
                // เส้นทางรอง: ต้องสแกนครบทุก shipment ของร้านที่สแกน
                customerCanSave = data['scanned'] == data['total'] && data['scanned'] > 0;
              }
              
            } else if (scannedMainRouteCustomers.isEmpty && scannedSubRouteCustomers.isNotEmpty) {
              // กรณีที่ 3: เส้นทางรองเท่านั้น - ต้องสแกนครบทุก shipment ของร้านที่สแกน
              if (isSubRouteCustomer) {
                customerCanSave = data['scanned'] == data['total'] && data['scanned'] > 0;
              }
            }
            
            data['canSave'] = customerCanSave;
            if (customerCanSave) {
              savableCustomers.add(entry.key);
            }
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // แสดงข้อมูลสถานะเส้นทาง
            if (snapshot.hasData) 
                          
            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: canSave
                    ? () => _saveAllData(customerProgress)
                    : null,
                icon: Icon(canSave ? Icons.save : Icons.lock, size: 16),
                label: Text(
                  buttonText,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: canSave
                      ? Colors.green.withOpacity(0.8)
                      : Colors.grey.withOpacity(0.3),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // Save all data to Firebase
  Future<void> _saveAllData(
    Map<String, Map<String, dynamic>> customerProgress,
  ) async {
    print('🚀 ═══════════════════════════════════════════════════');
    print('🚀 STARTING _saveAllData()');
    print('🚀 User ID: ${widget.member.id}');
    print('🚀 Selected Route: $_selectedRouteCode');
    print('🚀 Selected Tab: $_selectedTabIndex (${_selectedTabIndex == 0 ? "Goods" : "Invoices"})');
    print('🚀 Customer Progress entries: ${customerProgress.length}');
    print('🚀 ═══════════════════════════════════════════════════');
    
    // ✅ ป้องกันการบันทึกซ้ำซ้อน
    if (_isSaving) {
      print('⚠️ Already saving data, ignoring duplicate save request');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('กำลังบันทึกข้อมูลอยู่ กรุณารอสักครู่...'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    // ✅ ประกาศ dialogTimeout นอก try block เพื่อให้ catch block เข้าถึงได้
    Timer? dialogTimeout;

    try {
      print('� ═══════════════════════════════════════════════════');
      print('🚀 STARTING _saveAllData()');
      print('🚀 User ID: ${widget.member.id}');
      print('🚀 Selected Route: ${_selectedRouteCode ?? 'NULL'}');
      print('🚀 Customer Progress Count: ${customerProgress.length}');
      print('🚀 ═══════════════════════════════════════════════════');
      
      print('�📍 Getting GPS location...');
      
      // Get current location first
      final position = await _getCurrentLocation();
      if (position == null) {
        print('❌ GPS location failed - aborting save');
        setState(() {
          _isSaving = false;
        });
        return; // Error message already shown in _getCurrentLocation
      }
      
      print('✅ GPS location obtained: Lat=${position.latitude}, Lng=${position.longitude}');

      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.black87,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.orange),
              const SizedBox(height: 16),
              Text(
                'กำลังบันทึกข้อมูล...',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
      );

      // ✅ เพิ่ม Timeout สำหรับ Loading Dialog (60 วินาที)
      dialogTimeout = Timer(Duration(seconds: 60), () {
        if (mounted && Navigator.canPop(context)) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('⏱️ การบันทึกใช้เวลานานเกินไป กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ต'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 5),
            ),
          );
          setState(() {
            _isSaving = false;
          });
        }
      });

      int savedCount = 0;
      final errors = <String>[];

      print('🔍 Checking customerProgress for saving...');
      print('📊 Total customerProgress entries: ${customerProgress.length}');
      
      // ✅ เตรียมข้อมูลสำหรับส่ง API โดยจัดกลุ่มตาม memCode
      final apiCustomersMap = <String, Map<String, dynamic>>{};
      
      // ✅ ขั้นตอนที่ 1: เก็บข้อมูล scanned shipments ก่อนบันทึก (ก่อนที่จะถูกย้ายไป _savedShipments)
      print('📋 ═══════════════════════════════════════════════════');
      print('📋 STEP 1: COLLECTING SCANNED SHIPMENTS FOR API (BEFORE SAVE)');
      print('📋 ═══════════════════════════════════════════════════');
      
      for (final entry in customerProgress.entries) {
        final customerData = entry.value;
        final canSave = customerData['canSave'] == true;
        
        if (canSave) {
          final pickup = customerData['pickup'] as Pickup;
          final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
          
          // ✅ เก็บ scanned shipments ก่อนบันทึก (ตอนนี้ยังอยู่ใน _scannedItems)
          final scannedShipments = shipmentNumbers
              .where((shipmentNo) => _scannedItems[shipmentNo] == true)
              .toList();
          
          print('🔍 Customer ${pickup.memCode}: Total = ${shipmentNumbers.length}, Scanned NOW = ${scannedShipments.length}');
          print('   Scanned list: $scannedShipments');
          
          if (scannedShipments.isNotEmpty) {
            // ✅ ถ้ามี memCode นี้แล้ว ให้รวม shipments เข้าด้วยกัน
            if (apiCustomersMap.containsKey(pickup.memCode)) {
              final existing = apiCustomersMap[pickup.memCode]!;
              final existingShipments = existing['shipments'] as List<Map<String, dynamic>>;
              
              for (final shipmentNo in scannedShipments) {
                final alreadyExists = existingShipments.any(
                  (s) => s['shipmentNo'] == shipmentNo
                );
                if (!alreadyExists) {
                  existingShipments.add({
                    'shipmentNo': shipmentNo,
                    'status': 'shipped',
                  });
                }
              }
              print('📦 Updated customer ${pickup.memCode}: now ${existingShipments.length} shipments');
            } else {
              // สร้าง entry ใหม่
              apiCustomersMap[pickup.memCode] = {
                'memCode': pickup.memCode,
                'invoice': _selectedTabIndex == 0 ? 0 : 1,
                'shipments': scannedShipments.map((shipmentNo) => {
                  'shipmentNo': shipmentNo,
                  'status': 'shipped',
                }).toList(),
              };
              print('📦 Added new customer ${pickup.memCode}: ${scannedShipments.length} shipments');
            }
          } else {
            print('⚠️ Customer ${pickup.memCode}: No scanned shipments found');
          }
        }
      }
      
      print('📋 ═══════════════════════════════════════════════════');
      print('📋 SCANNED SHIPMENTS COLLECTION COMPLETED');
      print('📋 Total customers with scanned shipments: ${apiCustomersMap.length}');
      print('📋 ═══════════════════════════════════════════════════');
      
      // ✅ ขั้นตอนที่ 2: ตอนนี้เริ่มบันทึกข้อมูลลง Firebase
      print('💾 ═══════════════════════════════════════════════════');
      print('💾 STEP 2: SAVING DATA TO FIREBASE');
      print('💾 ═══════════════════════════════════════════════════');
      
      for (final entry in customerProgress.entries) {
        final customerData = entry.value;
        final canSave = customerData['canSave'] == true;
        final customerCode = entry.key;
        
        print('🔍 Customer $customerCode: canSave=$canSave');
        
        if (canSave) {
          try {
            final pickup = customerData['pickup'] as Pickup;
            print('💾 Attempting to save customer: $customerCode');
            await _saveCustomerData(pickup, position);
            savedCount++;
            print('✅ Successfully saved customer: $customerCode');
          } catch (e) {
            print('❌ Error saving customer $customerCode: $e');
            errors.add('${entry.key}: $e');
          }
        } else {
          print('⚠️ Skipping customer $customerCode - canSave is false');
        }
      }
      
      print('📊 ═══════════════════════════════════════════════════');
      print('📊 SAVE LOOP COMPLETED');
      print('📊 Saved Count: $savedCount');
      print('📊 Error Count: ${errors.length}');
      print('📊 API Customers Map Size: ${apiCustomersMap.length}');
      print('📊 ═══════════════════════════════════════════════════');
      
      // ✅ แปลง Map เป็น List สำหรับส่ง API
      final apiCustomers = apiCustomersMap.values.toList();
      
      print('🔍 DEBUG: apiCustomersMap size = ${apiCustomersMap.length}');
      print('🔍 DEBUG: apiCustomers size = ${apiCustomers.length}');
      print('🔍 DEBUG: userId = ${widget.member.id}');
      print('🔍 DEBUG: routeCode = ${_selectedRouteCode ?? 'NULL'}');
      print('🔍 DEBUG: position = lat:${position.latitude}, lng:${position.longitude}');
      
      // ✅ ส่งข้อมูลไปยัง API หลังจากบันทึก Firebase สำเร็จ
      if (apiCustomers.isNotEmpty) {
        print('📡 ═══════════════════════════════════════════════════');
        print('📡 Sending data to API...');
        print('📡 Total customers: ${apiCustomers.length}');
        print('📡 Customer list:');
        for (final customer in apiCustomers) {
          print('   - ${customer['memCode']}: ${(customer['shipments'] as List).length} shipments');
        }
        print('📡 ═══════════════════════════════════════════════════');
        
        try {
          await _sendDataToAPI(
            userId: widget.member.id,
            routeCode: _selectedRouteCode ?? '',
            position: position,
            customers: apiCustomers,
          );
          print('✅ API call successful');
        } catch (apiError) {
          print('⚠️ API call failed: $apiError');
          print('⚠️ API error stack trace: ${StackTrace.current}');
          // ไม่ block การทำงาน เพราะข้อมูลหลักบันทึกใน Firebase แล้ว
        }
      } else {
        print('📡 ❌ No customers to send to API (apiCustomers is empty!)');
        print('📡 Reason: apiCustomersMap had ${apiCustomersMap.length} entries');
      }

      // ✅ ยกเลิก Dialog Timeout หลังบันทึกเสร็จ
      dialogTimeout.cancel();

      // Close loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      // Refresh UI to update the display after saving
      if (mounted) {
        setState(() {
          // ✅ Force UI refresh - _savedShipments ถูกอัปเดตแล้วใน _saveCustomerData()
          // ข้อมูลจะถูกกรองอัตโนมัติเมื่อ rebuild
        });
        
        print('🔄 UI refreshed after save');
        print('📋 Current _savedShipments count: ${_savedShipments.length}');
        print('📋 Current _scannedItems count: ${_scannedItems.length}');
      }

      // Show result
      print('📊 ═══════════════════════════════════════════════════');
      print('📊 SAVE RESULTS SUMMARY');
      print('📊 Total Saved: $savedCount customers');
      print('📊 Total Errors: ${errors.length}');
      if (errors.isNotEmpty) {
        print('❌ Errors:');
        for (final error in errors) {
          print('   - $error');
        }
      }
      print('📊 ═══════════════════════════════════════════════════');
      
      if (mounted) {
        if (errors.isEmpty) {
          // บันทึกสำเร็จ - ลบข้อมูลการสแกนจาก storage
          print('🗑️ Clearing scanned data from storage...');
          await _clearScannedDataFromStorage();
          print('✅ Storage cleared');
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ บันทึกข้อมูลสำเร็จ: $savedCount ลูกค้า'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        } else {
          print('⚠️ Some errors occurred during save');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'บันทึกสำเร็จ: $savedCount ลูกค้า\nข้อผิดพลาด: ${errors.length} รายการ',
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('❌ ═══════════════════════════════════════════════════');
      print('❌ CRITICAL ERROR in _saveAllData()');
      print('❌ Error: $e');
      print('❌ Stack Trace: $stackTrace');
      print('❌ ═══════════════════════════════════════════════════');
      
      // ✅ ยกเลิก Dialog Timeout ถ้าเกิด error
      dialogTimeout?.cancel();
      
      // Close loading dialog if still open
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      // ✅ รีเซ็ต flag ในทุกกรณี
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // หา route ที่ถูกต้องสำหรับลูกค้าเฉพาะ
  String _findCorrectRouteForCustomer(Pickup pickup) {
    // ตรวจสอบในเส้นทางหลักก่อน
    final currentRouteData = _selectedTabIndex == 0 ? _routeGoodsPickups : _routeInvoicesPickups;
    
    // ตรวจสอบในเส้นทางหลัก
    if (currentRouteData[_selectedRouteCode]?.any((p) => p.memCode == pickup.memCode) == true) {
      print('🎯 Customer ${pickup.memCode} found in main route: $_selectedRouteCode');
      return _selectedRouteCode!;
    }
    
    // ตรวจสอบในเส้นทางรอง
    for (final routeCode in _allRouteCodes) {
      if (routeCode != _selectedRouteCode && 
          currentRouteData[routeCode]?.any((p) => p.memCode == pickup.memCode) == true) {
        print('🎯 Customer ${pickup.memCode} found in sub-route: $routeCode');
        return routeCode;
      }
    }
    
    // ถ้าไม่เจอ ใช้เส้นทางหลักเป็น fallback
    print('⚠️ Customer ${pickup.memCode} not found in any route, using main route: $_selectedRouteCode');
    return _selectedRouteCode!;
  }

  // Save individual customer data to Firebase
  Future<void> _saveCustomerData(Pickup pickup, Position position) async {
    // ✅ ลบการเช็ค _isSaving ออก เพราะ _saveAllData() เช็คแล้ว
    // _saveCustomerData() ถูกเรียกจาก _saveAllData() ที่มีการป้องกันการบันทึกซ้ำอยู่แล้ว
    
    print('💾 ═══════════════════════════════════════════════════');
    print('💾 Starting _saveCustomerData() for ${pickup.memCode}');
    print('💾 ═══════════════════════════════════════════════════');
    
    try {
      print('💾 Starting data save process...');
      
      final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
      final scannedShipments = shipmentNumbers
          .where((shipmentNo) => _scannedItems[shipmentNo] == true)
          .toList();

      if (scannedShipments.isEmpty) {
        throw Exception('ไม่พบรายการสแกนสำหรับ ${pickup.memCode}');
      }

      // หา route ที่ถูกต้องสำหรับลูกค้านี้
      final correctRouteCode = _findCorrectRouteForCustomer(pickup);
      final correctRouteName = _getRouteNameFromCode(correctRouteCode);

      // ระบุประเภทข้อมูล (goods หรือ invoices) ตาม Tab ที่เลือก
      print('🔍 Checking dataType for ${pickup.memCode}: pickup.invoice = ${pickup.invoice}, selectedTabIndex = $_selectedTabIndex');
      
      // ใช้แท็บที่เลือกเป็นหลัก แทนที่จะใช้ pickup.invoice
      final dataType = _selectedTabIndex == 0 ? 'goods' : 'invoices';
      
      // ตรวจสอบความสอดคล้อง
      final expectedInvoiceValue = _selectedTabIndex == 0 ? 0 : 1;
      if (pickup.invoice != expectedInvoiceValue) {
        print('⚠️ Warning: Tab mismatch! Selected tab: $_selectedTabIndex (expects invoice=$expectedInvoiceValue), but pickup.invoice = ${pickup.invoice}');
        print('   Using tab-based dataType: $dataType');
      }
      
      print('📦 Determined dataType: $dataType (based on selected tab)');
      
      // ✅ ใช้วันที่ปัจจุบัน (วันที่สแกนจริง) สำหรับ Shipping Collection
      final now = DateTime.now();
      final dateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      
      print('📅 Using current date for Shipping: $dateKey (scanned today)');
      print('� Original pickup date: ${pickup.originalDateKey ?? "not specified"} (for reference)');
      
      // ✅ ดึงข้อมูลเดิมจาก Firebase ก่อน
      final docId = '${pickup.memCode}_$dataType';
      final docRef = FirebaseFirestore.instance
          .collection('Logistics')
          .doc('shipping')
          .collection(widget.member.id)
          .doc(dateKey)
          .collection(correctRouteCode)
          .doc(docId);
      
      print('🔍 Checking existing data in Firebase...');
      print('🔥 Firebase Path: ${docRef.path}');
      
      DocumentSnapshot? existingDoc;
      try {
        existingDoc = await docRef.get().timeout(Duration(seconds: 5));
      } catch (e) {
        print('⚠️ Could not fetch existing document: $e');
        existingDoc = null;
      }
      
      // ✅ รวม shipments เข้ากับข้อมูลเดิม
      List<String> mergedScannedShipments = [];
      String mergedShipmentNo = '';
      
      if (existingDoc != null && existingDoc.exists) {
        final existingData = existingDoc.data() as Map<String, dynamic>;
        final existingScannedShipments = List<String>.from(existingData['scannedShipments'] ?? []);
        
        // รวม shipments โดยไม่ให้ซ้ำ
        final allShipments = <String>{...existingScannedShipments, ...scannedShipments};
        mergedScannedShipments = allShipments.toList()..sort();
        mergedShipmentNo = mergedScannedShipments.join(', ');
        
        print('📦 Merging with existing data:');
        print('   - Existing shipments: ${existingScannedShipments.length}');
        print('   - New shipments: ${scannedShipments.length}');
        print('   - Merged total: ${mergedScannedShipments.length}');
      } else {
        // ถ้ายังไม่มีข้อมูล ใช้ shipments ใหม่
        mergedScannedShipments = scannedShipments;
        mergedShipmentNo = scannedShipments.join(', ');
        print('📦 Creating new document with ${scannedShipments.length} shipments');
      }
      
      // Prepare data to save with merged shipments
      final dataToSave = {
        'shipmentNo': mergedShipmentNo, // ✅ ใช้ shipment ที่รวมแล้ว
        'originalShipmentNo': pickup.shipmentNo,
        'scannedShipments': mergedScannedShipments, // ✅ ใช้ shipment ที่รวมแล้ว
        'memCode': pickup.memCode,
        'memName': pickup.memName,
        'memAddress': pickup.memAddress,
        'mem_img': pickup.memImg, // เพิ่มรูปภาพ
        'memPhoneshop': pickup.memPhoneshop,
        'lgSet': pickup.lgSet,
        'lgBox': pickup.lgBox,
        'memTime': pickup.memTime,
        'invoice': _selectedTabIndex == 0 ? 0 : 1, // ใช้แท็บที่เลือกกำหนด invoice value
        'dataType': dataType, // เพิ่มประเภทข้อมูล
        'originalDateKey': pickup.originalDateKey, // ✅ เก็บวันที่ต้นฉบับจาก pickup (อ้างอิง)
        'scannedAt': FieldValue.serverTimestamp(),
        'routeCode': correctRouteCode, // ใช้ route ที่ถูกต้อง
        'routeName': correctRouteName, // ใช้ชื่อ route ที่ถูกต้อง
        'vehicleId': _selectedVehicle,
        'userId': widget.member.id,
        'status': 'shipped',
        'scannedCount': mergedScannedShipments.length, // ✅ ใช้จำนวนรวม
        'totalCount': shipmentNumbers.length,
        // GPS Location data
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'timestamp': position.timestamp.toIso8601String(),
      };

      print('💾 Saving $dataType to Firebase path: ${docRef.path}');
      print('📦 Shipping date (current): $dateKey');
      print('📦 Original pickup date: ${pickup.originalDateKey}');
      print('📦 Merged shipmentNo: $mergedShipmentNo');
      print('📦 Merged count: ${mergedScannedShipments.length}');
      
      try {
        // ✅ เพิ่ม logging สำหรับ debug
        print('🔥 Firebase: Starting batch operation...');
        print('   User ID: ${widget.member.id}');
        print('   Date Key: $dateKey');
        print('   Route Code: $correctRouteCode');
        print('   Customer Code: ${pickup.memCode}');
        print('   Data Type: $dataType');
        print('🔥 Document ID: $docId');
        
        // ใช้ Batch Operation สำหรับการบันทึกหลายรายการ (โครงสร้างใหม่)
        final batch = FirebaseFirestore.instance.batch();
        
        batch.set(docRef, dataToSave, SetOptions(merge: true));
        
        print('🔥 Firebase: Committing batch (timeout 15s)...');
        
        // Commit batch operation
        await batch.commit().timeout(
          Duration(seconds: 15),
          onTimeout: () {
            throw TimeoutException('Firebase batch commit timeout after 15 seconds');
          },
        );
        
        print('✅ Firebase batch commit SUCCESSFUL!');
        print('✅ Data saved to: ${docRef.path}');
        
        // ✅ Verify ว่าข้อมูลถูกบันทึกจริง
        try {
          print('🔍 Verifying saved data...');
          final verifyDoc = await docRef.get().timeout(Duration(seconds: 5));
          if (verifyDoc.exists) {
            print('✅ VERIFIED: Document exists in Firebase');
            print('📄 Saved data: ${verifyDoc.data()}');
          } else {
            print('❌ WARNING: Document NOT found after save!');
          }
        } catch (verifyError) {
          print('⚠️ Verification failed (but save might be successful): $verifyError');
        }
            
        print('✅ Firebase batch save completed for ${pickup.memCode} ($dataType) in route $correctRouteCode with docId: $docId');
        
        // 🎯 บันทึก Timeline Event สำหรับการรับพัสดุ (Pickup) - with timeout
        try {
          await _timelineService.recordPickupEvent(
            shippingItem: _convertPickupToShippingItem(pickup, scannedShipments, correctRouteCode),
            member: widget.member,
            note: 'รับพัสดุ ${dataType == 'goods' ? 'ลังสินค้า' : 'ใบวางบิล'} จำนวน ${scannedShipments.length} รายการ',
          ).timeout(Duration(seconds: 10));
          print('📝 Timeline pickup event recorded successfully for ${pickup.memCode}');
        } catch (timelineError) {
          print('⚠️ Failed to record timeline event for ${pickup.memCode}: $timelineError');
          // ไม่ block การบันทึกหลัก แค่ log warning
        }
        
      } catch (firebaseError) {
        print('❌ ═══════════════════════════════════════════════════');
        print('❌ FIREBASE SAVE ERROR for ${pickup.memCode}');
        print('❌ Error Type: ${firebaseError.runtimeType}');
        print('❌ Error Message: $firebaseError');
        print('❌ Stack Trace: ${StackTrace.current}');
        print('❌ ═══════════════════════════════════════════════════');
        rethrow; // ✅ Re-throw เพื่อให้ _saveAllData() จับได้
      }

      print(
        '✅ Saved $dataType data for ${pickup.memCode}: ${scannedShipments.length} shipments to route $correctRouteCode',
      );
      
      // เพิ่ม shipments ที่บันทึกแล้วลงใน _savedShipments
      for (final shipment in scannedShipments) {
        _savedShipments.add(shipment);
        print('➕ Added to _savedShipments: $shipment');
      }
      print('📋 อัปเดต _savedShipments: ปัจจุบันมี ${_savedShipments.length} รายการ');
      print('📋 _savedShipments content: ${_savedShipments.toList()}');
      
      // ลบสถานะ scanned ของ shipments ที่บันทึกแล้ว
      for (final shipment in scannedShipments) {
        _scannedItems.remove(shipment);
        print('➖ Removed from _scannedItems: $shipment');
      }

      // บันทึกการเปลี่ยนแปลงลง SharedPreferences (with timeout)
      try {
        await _saveScannedDataToStorage().timeout(Duration(seconds: 5));
        print('✅ SharedPreferences save completed');
      } catch (storageError) {
        print('⚠️ SharedPreferences save failed: $storageError');
        // ไม่ block การทำงาน เพราะข้อมูลหลักบันทึกแล้ว
      }

      // Update pickup status ใช้ route ที่ถูกต้อง วันที่ต้นฉบับ และ invoice type (with timeout)
      try {
        // ✅ ใช้ originalDateKey (วันที่ข้อมูลเข้ามาในระบบ) สำหรับการอัพเดท status
        final dateKeyForUpdate = pickup.originalDateKey ?? dateKey;
        final invoiceType = _selectedTabIndex == 0 ? 0 : 1; // ใช้แท็บที่เลือกกำหนด invoice type
        
        print('📅 Updating pickup status:');
        print('   - Date: $dateKeyForUpdate (originalDateKey)');
        print('   - Invoice type: $invoiceType (${invoiceType == 0 ? "goods" : "invoices"})');
        print('   - Customer: ${pickup.memCode}');
        
        await _pickupService.updatePickupStatus(
          correctRouteCode, // ใช้ route ที่ถูกต้อง
          pickup.memCode,
          'shipped',
          dateKey: dateKeyForUpdate, // ✅ ส่ง dateKey (วันที่ต้นฉบับ)
          invoiceType: invoiceType,  // ✅ ส่ง invoice type เพื่ออัพเดทเฉพาะ collection ที่ถูกต้อง
        ).timeout(Duration(seconds: 10));
        print('✅ Pickup status updated in ${invoiceType == 0 ? "goods" : "invoices"} collection for date: $dateKeyForUpdate');
      } catch (statusError) {
        print('⚠️ Status update failed for ${pickup.memCode}: $statusError');
        // Don't throw error since main data is saved
      }
    } catch (e) {
      print('❌ Error saving data for ${pickup.memCode}: $e');
      rethrow;
    } finally {
      // เสร็จสิ้นการบันทึกข้อมูล
      setState(() {
        _isSaving = false;
      });
      print('🏁 Data save process completed');
    }
  }

  // แปลง Pickup เป็น ShippingItem สำหรับ Timeline
  ShippingItem _convertPickupToShippingItem(
    Pickup pickup, 
    List<String> scannedShipments, 
    String routeCode
  ) {
    return ShippingItem(
      id: '${pickup.memCode}_${DateTime.now().millisecondsSinceEpoch}',
      memCode: pickup.memCode,
      memName: pickup.memName,
      memAddress: pickup.memAddress,
      memImg: pickup.memImg,
      routeCode: routeCode,
      routeName: _getRouteNameFromCode(routeCode),
      vehicleId: _selectedVehicle ?? '',
      userId: widget.member.id,
      shipmentNumbers: scannedShipments,
      shippedAt: DateTime.now(),
      updatedAt: DateTime.now(),                    // ✅ เพิ่ม updatedAt
      status: 'shipped',
      deliveryNote: '',
      deliveryPhotos: [],
      dataType: _selectedTabIndex == 0 ? 'goods' : 'invoices', // ✅ ใช้แท็บที่เลือกแทน
      scannedShipments: Map.fromIterable(         // ✅ เพิ่ม scannedShipments
        scannedShipments,
        key: (item) => item.toString(),
        value: (item) => true,
      ),
    );
  }

  // Global QR Code validation (ปรับปรุงให้ตรวจสอบเข้มงวดมากขึ้น)
  Future<void> _validateQRCodeGlobal(String qrText) async {
    if (qrText.trim().isEmpty) return;

    // Hide keyboard automatically after scanning
    UIUtils.hideKeyboard(context);

    final cleanQrText = qrText.trim();
    print('🔍 Validating QR Code: "$cleanQrText"');
    print('📦 Total pickup data: ${_pickupData.length}');

    // ตรวจสอบสถานะปัจจุบันของ shipment ก่อน
    if (_scannedItems.containsKey(cleanQrText) && _scannedItems[cleanQrText] == true) {
      print('⚠️ Shipment already scanned: $cleanQrText');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚠️ Shipment "$cleanQrText" ถูกสแกนไปแล้ว'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    
    if (_savedShipments.contains(cleanQrText)) {
      print('⚠️ Shipment already saved to system: $cleanQrText');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔒 Shipment "$cleanQrText" ถูกบันทึกลงระบบแล้ว'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Find matching pickup and shipment with exact match
    Pickup? matchingPickup;
    String? matchingShipment;

    for (final pickup in _pickupData) {
      final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
      print('🔍 Checking ${pickup.memCode}: ${shipmentNumbers.join(", ")}');

      // ใช้ exact match เท่านั้น - ไม่ยอมให้ partial match
      for (final shipmentNo in shipmentNumbers) {
        if (shipmentNo.trim() == cleanQrText) {
          matchingPickup = pickup;
          matchingShipment = shipmentNo.trim();
          print('✅ Exact match found: Customer ${pickup.memCode}, Shipment: $matchingShipment');
          break;
        }
      }
      
      if (matchingPickup != null) break;
    }

    if (matchingPickup != null && matchingShipment != null) {
      // ตรวจสอบซ้ำอีกครั้งก่อนบันทึก
      if (_scannedItems[matchingShipment] == true) {
        print('⚠️ Double-check: Shipment already scanned');
        return;
      }

      // QR Code ถูกต้องและยังไม่ได้สแกน - ทำเครื่องหมายว่าสแกนแล้ว
      if (mounted) {
        setState(() {
          _scannedItems[matchingShipment!] = true;
          print('🎯 Marked as scanned in _scannedItems: $matchingShipment');
          print('📊 Current _scannedItems: ${_scannedItems.keys.toList()}');
          print('📊 Total scanned items: ${_scannedItems.length}');
          print('🔍 Verification - shipment $matchingShipment is scanned: ${_scannedItems[matchingShipment] == true}');
        });
      }

      // บันทึกข้อมูลลง SharedPreferences ทันที
      await _saveScannedDataToStorage();

      print('✅ Successfully scanned: Customer ${matchingPickup.memCode}, Shipment: $matchingShipment');
      print('💾 Saved to storage and updated UI state');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ QR Code ตรงกัน: $matchingShipment\nลูกค้า: ${matchingPickup.memName}',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    } else {
      // ไม่พบ shipment ที่ตรงกับ QR code แบบ exact match
      print('❌ No exact match found for: "$cleanQrText"');
      
      // แสดงรายการ shipment ทั้งหมดเพื่อ debug (แสดงเพียงบางส่วน)
      final allShipments = <String>[];
      for (final pickup in _pickupData) {
        allShipments.addAll(_splitShipmentNumbers(pickup.shipmentNo));
      }
      print('📋 Available shipments (first 10): ${allShipments.take(10).join(", ")}${allShipments.length > 10 ? "..." : ""}');
      print('� Total available shipments: ${allShipments.length}');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ ไม่พบ QR Code นี้ในระบบ: "$cleanQrText"\nกรุณาตรวจสอบหมายเลขให้ถูกต้อง',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // Handle hardware scanner input (เช่น Summi L2)
  void _handleHardwareScannerInput(String character) {
    // รีเซ็ต timer เมื่อมีการรับข้อมูลใหม่
    _scannerTimer?.cancel();
    
    // เพิ่มตัวอักษรเข้าไปใน buffer
    if (character == '\n' || character == '\r') {
      // เมื่อพบ Enter หรือ Return แสดงว่าสแกนเสร็จแล้ว
      if (_scannerBuffer.isNotEmpty) {
        final scannedData = _scannerBuffer.trim();
        print('🔍 Hardware scanner input completed: "$scannedData"');
        
        // แสดงข้อมูลใน TextField ชั่วคราว
        setState(() {
          _searchController.text = scannedData;
        });
        
        // ประมวลผล QR code
        _validateQRCodeGlobal(scannedData).then((_) {
          // ล้าง TextField หลังจากประมวลผลเสร็จ และคงโฟกัส
          if (mounted) {
            setState(() {
              _searchController.clear();
            });
            // Keep focus on TextField after processing
            _searchFocusNode.requestFocus();
          }
        });
        
        // ล้าง buffer
        _scannerBuffer = '';
      }
    } else {
      // เพิ่มตัวอักษรใน buffer
      _scannerBuffer += character;
      
      // ตั้ง timeout เพื่อล้าง buffer ถ้าไม่มีข้อมูลเข้ามานานเกินไป
      _scannerTimer = Timer(Duration(milliseconds: 500), () {
        if (_scannerBuffer.isNotEmpty) {
          print('⏰ Scanner buffer timeout, clearing: "$_scannerBuffer"');
          _scannerBuffer = '';
        }
      });
    }
  }

  // Open Global QR Code Scanner
  void _openGlobalQRScanner() async {
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (context) => GlobalQRScannerScreen(
            onQRScanned: (scannedData) async {
              // Ensure we're still mounted before processing
              if (mounted) {
                // แสดงข้อมูลที่สแกนได้ใน TextField ชั่วคราว
                setState(() {
                  _searchController.text = scannedData;
                });
                
                // Keep TextField focused - don't hide keyboard
                UIUtils.hideKeyboard(context);
                
                // ประมวลผล QR code และคงโฟกัส TextField
                await _validateQRCodeGlobal(scannedData);
                
                // ล้าง TextField หลังจากประมวลผลเสร็จ และคงโฟกัส
                if (mounted) {
                  setState(() {
                    _searchController.clear();
                  });
                  // Request focus back to TextField after processing
                  _searchFocusNode.requestFocus();
                }
              }
            },
          ),
        ),
      );
    } catch (e) {
      print('Error opening global QR scanner: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถเปิดกล้องสแกน QR ได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ส่งข้อมูลไปยัง API
  Future<void> _sendDataToAPI({
    required String userId,
    required String routeCode,
    required Position position,
    required List<Map<String, dynamic>> customers,
  }) async {
    print('🌐 ═══════════════════════════════════════════════════');
    print('🌐 _sendDataToAPI() called');
    print('🌐 Parameters:');
    print('   - userId: $userId');
    print('   - routeCode: $routeCode');
    print('   - position: lat=${position.latitude}, lng=${position.longitude}');
    print('   - customers count: ${customers.length}');
    print('🌐 ═══════════════════════════════════════════════════');
    
    if (customers.isEmpty) {
      print('⚠️ No customers to send to API - aborting');
      return;
    }

    try {
      final apiUrl = 'https://www.wangpharma.com/API/1061/post-up.php';
      
      // ✅ ข้อมูล customers ที่ส่งเข้ามามี format ที่ถูกต้องอยู่แล้ว
      // ไม่ต้องแปลงอีก เพราะข้อมูลจาก apiCustomersMap มี format:
      // {
      //   'memCode': '...',
      //   'invoice': 0 or 1,
      //   'shipments': [
      //     {'shipmentNo': '...', 'status': 'shipped'}
      //   ]
      // }
      
      final requestBody = {
        'userId': userId,
        'routeCode': routeCode,
        'location': {
          'latitude': position.latitude,
          'longitude': position.longitude,
        },
        'customers': customers, // ✅ ใช้ customers ตรง ๆ ไม่ต้องแปลง
      };

      print('📡 ═══════════════════════════════════════════════════');
      print('📡 Preparing API Request');
      print('📡 URL: $apiUrl');
      print('📡 Method: POST');
      print('📡 Content-Type: application/json');
      print('📡 ═══════════════════════════════════════════════════');
      print('📡 Request Body:');
      print(json.encode(requestBody));
      print('📡 ═══════════════════════════════════════════════════');
      print('📡 Sending request...');

      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: json.encode(requestBody),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          print('⏱️ API request timeout after 15 seconds');
          throw TimeoutException('API request timeout after 15 seconds');
        },
      );

      print('📡 ═══════════════════════════════════════════════════');
      print('📡 API RESPONSE RECEIVED');
      print('📡 Status Code: ${response.statusCode}');
      print('📡 Response Headers: ${response.headers}');
      print('📡 Response Body: ${response.body}');
      print('📡 ═══════════════════════════════════════════════════');

      if (response.statusCode == 200) {
        print('✅ API call successful (Status 200)');
        try {
          final responseData = json.decode(response.body);
          print('📊 Parsed API Response Data:');
          print(json.encode(responseData));
        } catch (e) {
          print('⚠️ Could not parse API response as JSON: $e');
          print('⚠️ Raw response: ${response.body}');
        }
      } else {
        print('❌ API returned error status code: ${response.statusCode}');
        throw Exception('API returned status code: ${response.statusCode}');
      }
    } on TimeoutException catch (e) {
      print('❌ TIMEOUT: $e');
      rethrow;
    } catch (e, stackTrace) {
      print('❌ ERROR sending data to API: $e');
      print('❌ Stack trace: $stackTrace');
      rethrow;
    } finally {
      print('🌐 _sendDataToAPI() completed');
    }
  }

  // Check GPS and get current location
  Future<Position?> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณาเปิด GPS ก่อนทำการขึ้นของ'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return null;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // Permissions are denied
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('❌ กรุณาอนุญาตการเข้าถึงตำแหน่งก่อนทำการขึ้นของ'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // Permissions are denied forever
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณาเปิดสิทธิ์การเข้าถึงตำแหน่งในการตั้งค่า'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return null;
    }

    try {
      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      return position;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถรับตำแหน่ง GPS ได้: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _loadRouteAndPickupData({
    bool syncFromAPI = false,
    bool forceRefresh = false, // ✅ เพิ่ม parameter
  }) async {
    // ✅ ถ้า forceRefresh = true ล้าง cache ทั้งหมดก่อน
    if (forceRefresh) {
      print('🔄 Force refresh requested: Clearing all caches');
      DataCache.clearAllCache();
    }
    
    // ล้าง cache เมื่อโหลดข้อมูลใหม่
    _clearCaches();
    
    if (mounted) {
      setState(() {
        _isLoading = true;
        _statusMessage = syncFromAPI
            ? 'กำลังดึงข้อมูลจาก API...'
            : forceRefresh
                ? 'กำลังรีเฟรชข้อมูล...'
                : 'กำลังโหลดข้อมูลเส้นทาง...';
      });
    }

    try {
      // ดึงข้อมูลเส้นทางและรถที่เลือกไว้ (รวมเส้นทางรอง)
      final userId = widget.member.id;
      final allSelections = await _selectionService.getAllSelections(userId);
      
      final selectedRoute = allSelections['route'];
      final selectedRouteCode = allSelections['routeCode'];
      final selectedVehicle = allSelections['vehicle'];
      
      // รวบรวมเส้นทางทั้งหมดที่เลือก (หลัก + รอง)
      final allRouteCodes = await _selectionService.getAllSelectedRouteCodes(userId);
      final allRoutes = await _selectionService.getAllSelectedRoutes(userId);
      
      print('🎯 Loading data for all selected routes:');
      print('   - All route codes: ${allRouteCodes.join(", ")}');
      print('   - All route names: ${allRoutes.join(", ")}');

      if (mounted) {
        setState(() {
          _selectedRoute = selectedRoute;
          _selectedRouteCode = selectedRouteCode;
          _selectedVehicle = selectedVehicle;
        });
      }

      if (allRouteCodes.isNotEmpty) {
        if (mounted) {
          setState(() {
            _statusMessage = syncFromAPI
                ? 'กำลังซิงค์ข้อมูลจาก API...'
                : 'กำลังโหลดข้อมูลลูกค้า...';
          });
        }

        // เพิ่มการดึงข้อมูลจาก API ก่อน (ถ้าต้องการ) - ใช้เฉพาะเส้นทางหลัก
        if (syncFromAPI && selectedRouteCode != null) {
          try {
            if (mounted) {
              setState(() {
                _statusMessage = 'กำลังเชื่อมต่อ API...';
              });
            }

            // เรียกใช้ฟังก์ชัน syncPickupData เพื่อดึงและเก็บข้อมูล (เส้นทางหลักเท่านั้น)
            await _pickupService.syncPickupData(selectedRouteCode);

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ ซิงค์ข้อมูลจาก API สำเร็จ'),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('⚠️ การซิงค์จาก API ล้มเหลว: $e'),
                  backgroundColor: Colors.orange,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
            // ดำเนินการต่อด้วยข้อมูลใน Firebase
          }
        }

        // ดึงข้อมูล pickup จาก Firestore (หลังจาก sync API แล้ว)
        if (mounted) {
          setState(() {
            _statusMessage = 'กำลังโหลดข้อมูลลูกค้า...';
          });
        }

        // โหลดข้อมูลจากทุกเส้นทาง (หลัก + รอง)
        await _loadPickupDataFromAllRoutes(allRouteCodes, forceRefresh: forceRefresh);

        // โหลดข้อมูลการสแกนที่เก็บไว้ในเครื่อง
        await _loadScannedDataFromStorage();

        // 🎯 ทำความสะอาดข้อมูลเก่าที่ล้าสมัยทุกครั้งหลังจากโหลดข้อมูลใหม่
        _validateAndCleanScannedData();

        // โหลดข้อมูลที่บันทึกแล้วจากเส้นทางรองเพื่อซ่อนจากการแสดงผล
        await _loadCrossRouteShippedData();
        print('🎯 Cross-route data loaded and hidden from main route display');

        // Reset states เมื่อโหลดข้อมูลใหม่ เพื่อให้แสดงผลถูกต้อง
        // ไม่ต้อง clear _scannedItems และ _savedShipments เพราะโหลดจาก storage แล้ว

        // รวมข้อมูลทั้งหมดเพื่อแสดงผล
        final allPickups = [..._goodsPickups, ..._invoicesPickups];
        
        // Set pickup data first และให้แสดงผลได้ทันที
        if (mounted) {
          setState(() {
            _pickupData = _getCurrentTabPickups(); // ใช้ข้อมูลตาม tab ที่เลือก
            _statusMessage = allPickups.isEmpty
                ? 'ไม่พบข้อมูลลูกค้าในเส้นทางที่เลือก (${allRouteCodes.join(", ")})'
                : 'กำลังตรวจสอบสถานะการขึ้นของ... (${allPickups.length} รายการ)';
          });
        }

        // ดึงสถานะการขึ้นของแบบ background เพื่อไม่ให้ UI ค้าง (ทุกเส้นทาง)
        _loadPickupStatusesForAllRoutes(allRouteCodes).then((_) {
          if (mounted) {
            setState(() {
              _statusMessage = 'พร้อมใช้งาน (${allRoutes.length} เส้นทาง)';
              _pickupData = _getCurrentTabPickups(); // อัปเดตข้อมูลตาม tab ที่เลือก
            });
          }
        });

        print('🎯 Load completed:');
        print('   - Total goods pickups: ${_goodsPickups.length}');
        print('   - Total invoices pickups: ${_invoicesPickups.length}');
        print('   - Scanned items: ${_scannedItems.length}');
        print('   - Routes loaded: ${allRoutes.join(", ")}');
      } else {
        if (mounted) {
          setState(() {
            _statusMessage = 'ไม่พบข้อมูลเส้นทางที่เลือก';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'เกิดข้อผิดพลาด: $e';
        });
      }
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // โหลดข้อมูลจากทุกเส้นทางที่เลือก (หลัก + รอง) และจัดเก็บแยกตามเส้นทาง
  Future<void> _loadPickupDataFromAllRoutes(
    List<String> routeCodes,
    {bool forceRefresh = false} // ✅ เพิ่ม parameter
  ) async {
    try {
      print('🔍 Loading pickup data from all routes: ${routeCodes.join(", ")} (forceRefresh=$forceRefresh)');
      
      // รีเซ็ตข้อมูล
      _routeGoodsPickups.clear();
      _routeInvoicesPickups.clear();
      _routeNames.clear();
      _allRouteCodes = List.from(routeCodes);
      
      final allGoodsPickups = <Pickup>[];
      final allInvoicesPickups = <Pickup>[];
      
      // โหลดข้อมูลจากแต่ละเส้นทาง
      for (final routeCode in routeCodes) {
        try {
          print('📍 Loading data for route: $routeCode');
          
          // โหลดข้อมูลแบบ parallel (รวดเร็วกว่า)
          // ✅ ส่ง forceRefresh flag ไปด้วย
          final [goodsPickups, invoicesPickups] = await Future.wait([
            _getPickupsFromFirebase(routeCode, 'goods', forceRefresh: forceRefresh),
            _getPickupsFromFirebase(routeCode, 'invoices', forceRefresh: forceRefresh),
          ]);
          
          _routeGoodsPickups[routeCode] = goodsPickups;
          allGoodsPickups.addAll(goodsPickups);
          print('📦 Route $routeCode: ${goodsPickups.length} goods pickups');
          
          _routeInvoicesPickups[routeCode] = invoicesPickups;
          allInvoicesPickups.addAll(invoicesPickups);
          print('📄 Route $routeCode: ${invoicesPickups.length} invoices pickups');
          
          // เก็บชื่อเส้นทางจาก pickup ตัวแรก (ถ้ามี)
          if (goodsPickups.isNotEmpty || invoicesPickups.isNotEmpty) {
            // ใช้ชื่อจาก pickup ตัวแรกที่มีข้อมูล
            final samplePickup = goodsPickups.isNotEmpty ? goodsPickups.first : invoicesPickups.first;
            
            // พยายามดึงชื่อเส้นทางจากข้อมูล pickup
            String? routeName;
            
            // ตรวจสอบ field ที่มีชื่อเส้นทาง (ใช้ field ที่มีจริงใน Pickup model)
            if (samplePickup.memRoute.isNotEmpty) {
              routeName = samplePickup.memRoute;
            }
            
            // ถ้ายังไม่มี ให้ใช้ route code แทน
            _routeNames[routeCode] = routeName ?? routeCode;
            print('🏷️ Route $routeCode name: ${_routeNames[routeCode]}');
          } else {
            // ถ้าไม่มีข้อมูล ให้ใช้ route code เป็นชื่อ
            _routeNames[routeCode] = routeCode;
          }
          
        } catch (e) {
          print('⚠️ Error loading data for route $routeCode: $e');
          // เก็บข้อมูลเป็น list ว่าง เพื่อไม่ให้เกิด error ในการแสดงผล
          _routeGoodsPickups[routeCode] = [];
          _routeInvoicesPickups[routeCode] = [];
          _routeNames[routeCode] = routeCode;
        }
      }
      
      if (mounted) {
        setState(() {
          _goodsPickups = allGoodsPickups;
          _invoicesPickups = allInvoicesPickups;
        });
      }
      
      print('🎯 Total loaded from all routes:');
      print('   - Total goods pickups: ${allGoodsPickups.length}');
      print('   - Total invoices pickups: ${allInvoicesPickups.length}');
      print('   - Route names: $_routeNames');
      
    } catch (e) {
      print('❌ Error loading pickup data from all routes: $e');
      // Fallback to main route only
      if (routeCodes.isNotEmpty) {
        try {
          await _loadPickupDataFromBothCollections(routeCodes.first, forceRefresh: forceRefresh);
          print('✅ Fallback to main route only: ${routeCodes.first}');
        } catch (fallbackError) {
          print('❌ Fallback also failed: $fallbackError');
          setState(() {
            _goodsPickups = [];
            _invoicesPickups = [];
            _routeGoodsPickups.clear();
            _routeInvoicesPickups.clear();
          });
        }
      }
    }
  }
  
  // โหลดข้อมูลจากทั้งสอง collection (goods และ invoices) สำหรับเส้นทางเดียว
  Future<void> _loadPickupDataFromBothCollections(
    String routeCode,
    {bool forceRefresh = false} // ✅ เพิ่ม parameter
  ) async {
    try {
      print('🔍 Loading pickup data from both collections for route: $routeCode (forceRefresh=$forceRefresh)');
      
      // โหลดข้อมูลแบบ parallel (รวดเร็วกว่า)
      final [goodsPickups, invoicesPickups] = await Future.wait([
        _getPickupsFromFirebase(routeCode, 'goods', forceRefresh: forceRefresh),
        _getPickupsFromFirebase(routeCode, 'invoices', forceRefresh: forceRefresh),
      ]);
      
      print('📦 Loaded ${goodsPickups.length} goods pickups');
      print('📄 Loaded ${invoicesPickups.length} invoices pickups');
      
      if (mounted) {
        setState(() {
          _goodsPickups = goodsPickups;
          _invoicesPickups = invoicesPickups;
        });
      }
      
    } catch (e) {
      print('❌ Error loading pickup data from both collections: $e');
      // Fallback to old structure
      try {
        final fallbackPickups = await _pickupService.getPickupsByRoute(routeCode);
        if (mounted) {
          setState(() {
            _goodsPickups = fallbackPickups;
            _invoicesPickups = [];
          });
        }
        print('✅ Fallback to old structure: ${fallbackPickups.length} pickups');
      } catch (fallbackError) {
        print('❌ Fallback also failed: $fallbackError');
        setState(() {
          _goodsPickups = [];
          _invoicesPickups = [];
        });
      }
    }
  }
  
  // โหลดสถานะการขึ้นของจากทุกเส้นทาง
  Future<void> _loadPickupStatusesForAllRoutes(List<String> routeCodes) async {
    try {
      print('🔍 Loading pickup statuses for all routes: ${routeCodes.join(", ")}');
      
      // รวมข้อมูลสถานะจากทุกเส้นทาง
      final combinedStatuses = <String, String>{};
      
      for (final routeCode in routeCodes) {
        try {
          final statuses = await _pickupService.getPickupStatuses(routeCode);
          combinedStatuses.addAll(statuses);
          print('📊 Route $routeCode: ${statuses.length} status items');
        } catch (e) {
          print('⚠️ Error loading statuses for route $routeCode: $e');
        }
      }
      
      // ดึงข้อมูลที่บันทึกแล้วจาก shipping collection (ทุกเส้นทาง)
      for (final routeCode in routeCodes) {
        try {
          await _loadShippedDataFromFirebase(routeCode);
        } catch (e) {
          print('⚠️ Error loading shipped data for route $routeCode: $e');
        }
      }
      
      // ✅ แก้ไข: ไม่ auto-mark shipment ว่าสแกนแล้วจาก status เพราะอาจเป็น shipment ใหม่
      // ข้อมูลการสแกนจริงจะมาจาก SharedPreferences และ Firebase shipping collection เท่านั้น
      print('🔍 Pickup status loading completed without auto-marking as scanned');
      print('📋 Combined statuses loaded: ${combinedStatuses.length} customers');
      
      // Log สถานะแต่ไม่ mark เป็น scanned
      final allPickups = [..._goodsPickups, ..._invoicesPickups];
      for (final pickup in allPickups) {
        final status = combinedStatuses[pickup.memCode] ?? 'pending';
        if (status == 'shipped') {
          print('📦 Customer ${pickup.memCode} has shipped status (but not auto-marking shipments as scanned)');
        }
      }
      
      print('📊 Final scanned items from all routes: ${_scannedItems.length}');
    } catch (e) {
      print('❌ Error loading pickup statuses for all routes: $e');
    }
  }
  
  // ดึงข้อมูลจาก Firebase collection เฉพาะ (ใช้โครงสร้างใหม่และ cache)
  Future<List<Pickup>> _getPickupsFromFirebase(
    String routeCode, 
    String dataType,
    {bool forceRefresh = false} // ✅ เพิ่ม parameter
  ) async {
    final cacheKey = 'pickup_${routeCode}_${dataType}';
    
    // ✅ ถ้า forceRefresh = true ให้ลบ cache ก่อน
    if (forceRefresh) {
      print('🔄 Force refresh: Invalidating cache for $cacheKey');
      DataCache.invalidateCache(cacheKey);
    }
    
    return await DataCache.getCachedPickups(cacheKey, () async {
      try {
        final now = DateTime.now();
        final yesterday = now.subtract(Duration(days: 1));
        
        // สร้าง date keys สำหรับวันนี้และเมื่อวาน
        final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final yesterdayKey = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
        
        print('📍 Getting $dataType pickups using NEW structure (forceRefresh=$forceRefresh):');
        print('   - Today: Logistics/pickup/$todayKey/$dataType/$routeCode');
        print('   - Yesterday: Logistics/pickup/$yesterdayKey/$dataType/$routeCode');
        
        final pickups = <Pickup>[];
        
        // ดึงข้อมูลจากทั้งสองวันแบบ parallel
        final futures = [todayKey, yesterdayKey].map((dateKey) => 
          _fetchPickupsFromDate(dateKey, dataType, routeCode)
        );
        
        final results = await Future.wait(futures);
        
        // รวมข้อมูลจากทุกวัน
        for (final dayPickups in results) {
          pickups.addAll(dayPickups);
        }
        
        print('✅ Total pickups found: ${pickups.length} items for $dataType/$routeCode');
        return pickups;
        
      } catch (e) {
        print('❌ Error getting pickups from Firebase: $e');
        return <Pickup>[];
      }
    });
  }
  
  // ดึงข้อมูลจากวันที่เฉพาะ (โครงสร้างใหม่)
  Future<List<Pickup>> _fetchPickupsFromDate(String dateKey, String dataType, String routeCode) async {
    try {
      // โครงสร้างใหม่: Logistics/pickup/{dateKey}/{dataType}/{routeCode}
      final snapshot = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('pickup')
          .collection(dateKey)
          .doc(dataType)
          .collection(routeCode)
          .get()
          .timeout(Duration(seconds: 10));
      
      print('📅 Date $dateKey ($dataType/$routeCode): Found ${snapshot.docs.length} documents');
      
      final pickups = <Pickup>[];
      
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          data['memCode'] = doc.id; // ใช้ document ID เป็น memCode
          data['dateKey'] = dateKey; // ✅ เพิ่มข้อมูลวันที่เพื่อ tracking
          data['originalDateKey'] = dateKey; // ✅ เก็บวันที่ต้นทางของข้อมูล (สำคัญสำหรับการบันทึก)
          data['dataType'] = dataType; // เพิ่มประเภทข้อมูล
          data['routeCode'] = routeCode; // เพิ่มรหัสเส้นทาง
          
          // ตรวจสอบข้อมูลที่จำเป็น
          if (doc.id.trim().isEmpty || 
              data['memName']?.toString().trim().isEmpty == true ||
              data['shipmentNo']?.toString().trim().isEmpty == true) {
            print('⚠️ Skipping incomplete pickup ${doc.id}: missing required fields');
            continue;
          }
          
          final pickup = Pickup.fromFirestore(data);
          pickups.add(pickup);
          print('✅ Added pickup ${doc.id} from $dateKey (originalDateKey: ${pickup.originalDateKey})');
        } catch (e) {
          print('⚠️ Error parsing pickup ${doc.id} from $dateKey: $e');
        }
      }
      
      return pickups;
    } catch (e) {
      print('❌ Error fetching pickups from $dateKey/$dataType/$routeCode: $e');
      return <Pickup>[];
    }
  }
  
  // ดึงข้อมูล pickup ตาม tab ที่เลือก
  List<Pickup> _getCurrentTabPickups() {
    return _selectedTabIndex == 0 ? _goodsPickups : _invoicesPickups;
  }
  
  // นับจำนวนลูกค้าที่ไม่ซ้ำกันในแต่ละ tab
  int _getUniqueCustomerCount(List<Pickup> pickups) {
    final uniqueCustomers = <String>{};
    for (final pickup in pickups) {
      // ตรวจสอบว่าข้อมูลลูกค้าครบถ้วนและยังไม่ได้บันทึก
      if (pickup.memCode.isNotEmpty && 
          pickup.memName.isNotEmpty && 
          pickup.shipmentNo.isNotEmpty) {
        final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
        // ตรวจสอบว่ามี shipment ที่ยังไม่ได้บันทึกหรือไม่
        final hasUnshippedItems = shipmentNumbers.any((shipment) => 
          !_savedShipments.contains(shipment));
        
        if (hasUnshippedItems) {
          uniqueCustomers.add(pickup.memCode);
        }
      }
    }
    return uniqueCustomers.length;
  }
  
  // สร้าง UI สำหรับแถบ
  Widget _buildDataTypeTabs() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(
              index: 0,
              title: 'ลังสินค้า',
              icon: Icons.inventory_2,
              count: _getUniqueCustomerCount(_goodsPickups),
              color: Colors.blue,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildTabButton(
              index: 1,
              title: 'ใบวางบิล',
              icon: Icons.receipt_long,
              count: _getUniqueCustomerCount(_invoicesPickups),
              color: Colors.green,
            ),
          ),
        ],
      ),
    );
  }
  
  // สร้างปุ่มแถบ
  Widget _buildTabButton({
    required int index,
    required String title,
    required IconData icon,
    required int count,
    required Color color,
  }) {
    final isSelected = _selectedTabIndex == index;
    
    return GestureDetector(
      onTap: () {
        if (mounted) {
          setState(() {
            _selectedTabIndex = index;
            _pickupData = _getCurrentTabPickups();
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected 
              ? color.withOpacity(0.2)
              : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected 
                ? color.withOpacity(0.5)
                : Colors.white.withOpacity(0.2),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? color : Colors.white.withOpacity(0.7),
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white.withOpacity(0.7),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  count.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }



  // ดึงข้อมูลที่ขึ้นของแล้วจาก shipping collection
  Future<void> _loadShippedDataFromFirebase(String routeCode) async {
    try {
      print('🔍 Loading shipped data for route: $routeCode');

      // Get date keys for today and yesterday only
      final now = DateTime.now();
      final yesterday = now.subtract(Duration(days: 1));
      
      final dateKeys = [
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}',
      ];
      
      print('🔍 Scanning for dates: ${dateKeys.join(', ')}');
      
      // โหลดข้อมูลที่บันทึกแล้วจากเส้นทางหลักก่อน
      await _loadMainRouteShippedData(routeCode, dateKeys);
      print('✅ Loaded main route shipped data');
      
      // โหลดข้อมูลที่บันทึกแล้วจากเส้นทางรอง เพื่อซ่อนจากการแสดงผล
      await _loadCrossRouteShippedData();
      print('✅ Loaded cross-route shipped data for hiding from display');
      
      print('📋 Final _savedShipments: ${_savedShipments.length} items');
      print('📋 _savedShipments content: ${_savedShipments.toList()}');
    } catch (e) {
      print('❌ Error loading shipped data from Firebase: $e');
    }
  }

  // โหลดข้อมูลที่บันทึกแล้วจากเส้นทางหลัก
  Future<void> _loadMainRouteShippedData(String routeCode, List<String> dateKeys) async {
    try {
      print('🔍 Loading main route shipped data for route: $routeCode');
      int mainRouteShippedItems = 0;
      
      // โหลดข้อมูลจากเส้นทางปัจจุบันเท่านั้น
      final userId = widget.member.id;
      
      for (final dateKey in dateKeys) {
        try {
          final routeDoc = await FirebaseFirestore.instance
              .collection('Logistics')
              .doc('shipping')
              .collection(userId)
              .doc(dateKey)
              .collection(routeCode)
              .get()
              .timeout(Duration(seconds: 3));

          for (final customerDoc in routeDoc.docs) {
            try {
              final data = customerDoc.data();
              final scannedShipments = List<String>.from(data['scannedShipments'] ?? []);
              
              if (scannedShipments.isNotEmpty) {
                print('📦 Main route: Found ${scannedShipments.length} shipped items for customer ${customerDoc.id} on $dateKey');
                
                for (final shipmentNo in scannedShipments) {
                  if (!_savedShipments.contains(shipmentNo)) {
                    _savedShipments.add(shipmentNo);
                    mainRouteShippedItems++;
                    print('🏷️ Main route marked as shipped: $shipmentNo (customer ${customerDoc.id} on $dateKey)');
                  }
                }
              }
            } catch (e) {
              print('⚠️ Error processing customer ${customerDoc.id}: $e');
            }
          }
        } catch (e) {
          print('⚠️ Error loading route $routeCode for date $dateKey: $e');
        }
      }
      
      print('✅ Main route loaded $mainRouteShippedItems shipped items');
    } catch (e) {
      print('❌ Error loading main route shipped data: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, all: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Section
            GlassContainer(
              child: Row(
                children: [
                  Icon(
                    Icons.local_shipping,
                    size: DesignSystem.responsiveIconSize(context, 36, minSize: 24, maxSize: 52),
                    color: Colors.white,
                  ),
                  context.widthBox(16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ระบบขึ้นของ',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            context.heightBox(12),

            // QR Scanner Section
            GlassContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white.withOpacity(0.8),
                        size: DesignSystem.responsiveIconSize(context, 24, minSize: 18, maxSize: 36),
                      ),
                      context.widthBox(8),
                      Text(
                        'สแกน QR Code',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                  context.heightBox(12),
                  Row(
                    children: [
                      Expanded(
                        child: RawKeyboardListener(
                          focusNode: _searchFocusNode,
                          autofocus: true, // เปิดใช้ auto focus เพื่อรับข้อมูลจาก hardware scanner
                          onKey: (RawKeyEvent event) {
                            // รับข้อมูลจาก hardware scanner (เช่น Summi L2)
                            if (event is RawKeyDownEvent) {
                              final character = event.character;
                              if (character != null) {
                                _handleHardwareScannerInput(character);
                              }
                            }
                          },
                          child: TextField(
                            controller: _searchController,
                            readOnly: true, // ป้องกันการพิมพ์จากคีบอร์ด
                            enableInteractiveSelection: false, // ป้องกันการเลือกและคัดลอกข้อความ
                            onChanged: (value) {
                              // Just trigger UI rebuild for suffix icon
                              if (mounted) {
                                setState(() {});
                              }
                            },
                            onSubmitted: (value) async {
                              if (value.isNotEmpty) {
                                await _validateQRCodeGlobal(value);
                                _searchController.clear();
                              }
                            },
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'สแกน QR Code',
                              hintStyle: TextStyle(
                                color: Colors.white.withOpacity(0.6),
                              ),
                              prefixIcon: Icon(
                                Icons.qr_code,
                                color: Colors.white.withOpacity(0.7),
                              ),
                              suffixIcon: _searchController.text.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.send,
                                        color: Colors.orange.withOpacity(0.8),
                                      ),
                                      onPressed: () async {
                                        if (_searchController.text.isNotEmpty) {
                                          await _validateQRCodeGlobal(
                                            _searchController.text,
                                          );
                                          _searchController.clear();
                                          // Keep focus on TextField after processing
                                          _searchFocusNode.requestFocus();
                                        }
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: DesignSystem.responsiveSymmetric(
                                context,
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      context.widthBox(8),
                      Container(
                        height: DesignSystem.responsiveSpacing(context, 48, minSpacing: 40, maxSpacing: 64),
                        width: DesignSystem.responsiveSpacing(context, 48, minSpacing: 40, maxSpacing: 64),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(
                            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                          ),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.5),
                          ),
                        ),
                        child: IconButton(
                          onPressed: _openGlobalQRScanner,
                          icon: Icon(
                            Icons.camera_alt,
                            color: Colors.orange[300],
                            size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                          ),
                          tooltip: 'เปิดกล้องสแกน QR',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            context.heightBox(12),

            // Data Type Tabs
            _buildDataTypeTabs(),

            context.heightBox(12),

            // Content Area
            Expanded(
              child: Stack(
                children: [
                  GlassContainer(
                    child: _isLoading
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                            context.heightBox(16),
                            Text(
                              _statusMessage,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        color: Colors.white,
                        backgroundColor: Colors.blue.shade700,
                        onRefresh: () async {
                          print('🔄 Pull-to-refresh triggered - Force refresh enabled');
                          await _loadRouteAndPickupData(syncFromAPI: false, forceRefresh: true);
                        },
                        child: _pickupData.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: MediaQuery.of(context).size.height * 0.5,
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.inbox_outlined,
                                        size: DesignSystem.responsiveIconSize(context, 80, minSize: 56, maxSize: 120),
                                        color: Colors.white.withOpacity(0.7),
                                      ),
                                      context.heightBox(16),
                                      Text(
                                        'ไม่มีข้อมูลลูกค้า',
                                        style: Theme.of(context).textTheme.headlineMedium
                                            ?.copyWith(
                                              color: Colors.white.withOpacity(0.8),
                                            ),
                                      ),
                                      context.heightBox(8),
                                      Text(
                                        _statusMessage,
                                        style: Theme.of(context).textTheme.bodyLarge
                                            ?.copyWith(
                                              color: Colors.white.withOpacity(0.6),
                                            ),
                                        textAlign: TextAlign.center,
                                      ),
                                      context.heightBox(16),
                                      Text(
                                        '⬇️ ลากลงเพื่อรีเฟรช',
                                        style: Theme.of(context).textTheme.bodyMedium
                                            ?.copyWith(
                                              color: Colors.white.withOpacity(0.5),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : _buildShipmentList(),
                      ),
                  ),
                  // Saving overlay
                  if (_isSaving)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(
                          DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                        ),
                      ),
                      child: Center(
                        child: GlassContainer(
                          width: DesignSystem.responsiveSpacing(context, 200, minSpacing: 160, maxSpacing: 320),
                          height: DesignSystem.responsiveSpacing(context, 120, minSpacing: 96, maxSpacing: 200),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                              context.heightBox(16),
                              Text(
                                'กำลังบันทึกข้อมูล...',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w500,
                                    ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Build Shipment List Widget แยกตามเส้นทาง
  Widget _buildShipmentList() {
    // จัดกลุ่มข้อมูลตามเส้นทาง
    final routeGroups = <String, Map<String, dynamic>>{};
    
    print('🔍 ═════════════════════════════════════════════════');
    print('🔍 BUILDING SHIPMENT LIST');
    print('🔍 ═════════════════════════════════════════════════');
    print('📋 Current _savedShipments: ${_savedShipments.length} items');
    print('📋 _savedShipments content: ${_savedShipments.take(20).toList()}${_savedShipments.length > 20 ? "..." : ""}');
    print('📋 Current _scannedItems: ${_scannedItems.entries.where((e) => e.value).length} items');
    print('📊 Total pickup data: ${_pickupData.length} pickups');
    print('🛣️ Processing ${_allRouteCodes.length} routes: ${_allRouteCodes.join(", ")}');
    
    // เก็บข้อมูลจากทุกเส้นทาง
    final currentRouteData = _selectedTabIndex == 0 ? _routeGoodsPickups : _routeInvoicesPickups;
    
    for (final routeCode in _allRouteCodes) {
      final routePickups = currentRouteData[routeCode] ?? [];
      if (routePickups.isEmpty) continue;
      
      final customerShipments = <String, Map<String, dynamic>>{};
      
      for (final pickup in routePickups) {
        // กรองข้อมูลที่ไม่สมบูรณ์
        if (pickup.memCode.trim().isEmpty || 
            pickup.memName.trim().isEmpty || 
            pickup.shipmentNo.trim().isEmpty) {
          continue;
        }
        
        final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
        final validShipmentNumbers = shipmentNumbers
            .where((shipment) => shipment.trim().isNotEmpty)
            .toList();
            
        if (validShipmentNumbers.isEmpty) {
          continue;
        }

        // Count total and scanned items for this pickup
        int totalItems = validShipmentNumbers.length;
        int scannedItems = 0;
        int hiddenItems = 0;
        final shipmentList = <Map<String, dynamic>>[];

        // Check each shipment in this pickup
        for (final shipmentNo in validShipmentNumbers) {
          final isScanned = _scannedItems[shipmentNo] == true;
          final isSaved = _savedShipments.contains(shipmentNo);

          // ✅ นับ scanned เฉพาะที่ยังไม่ได้บันทึก
          if (isScanned && !isSaved) {
            scannedItems++;
          }
          
          // นับ items ที่บันทึกแล้ว (เพื่อซ่อน)
          if (isSaved) {
            hiddenItems++;
            print('  🔒 Hiding saved shipment: $shipmentNo (customer: ${pickup.memCode})');
          }

          // แสดงเฉพาะ shipments ที่ยังไม่ได้บันทึกลงระบบ
          if (!isSaved) {
            shipmentList.add({
              'shipmentNo': shipmentNo,
              'isScanned': isScanned,
              'isSaved': isSaved,
            });
          }
        }

        // ✅ คำนวณจำนวน shipment ที่ยังไม่ได้บันทึก
        final remainingItems = totalItems - hiddenItems;

        // เก็บข้อมูลลูกค้าที่มี shipments ที่ยังไม่บันทึก
        if (shipmentList.isNotEmpty) {
          print('  📦 Customer ${pickup.memCode}: ${shipmentList.length} remaining shipments (hidden: $hiddenItems, scanned: $scannedItems/$remainingItems)');
          customerShipments[pickup.memCode] = {
            'pickup': pickup,
            'shipments': shipmentList,
            'scannedCount': scannedItems,  // จำนวนที่สแกนแล้ว (ไม่รวมที่บันทึกแล้ว)
            'totalCount': remainingItems,   // ✅ จำนวนที่เหลือ (ไม่รวมที่บันทึกแล้ว)
            'hiddenCount': hiddenItems,     // จำนวนที่บันทึกแล้ว (ซ่อน)
            'isFullyScanned': scannedItems == remainingItems && remainingItems > 0, // ✅ เช็คว่าสแกนครบจากที่เหลือ
          };
        } else if (hiddenItems > 0) {
          print('  ✅ Customer ${pickup.memCode}: All $hiddenItems shipments are saved - FULLY HIDDEN');
        }
      }
      
      // เก็บกลุ่มเส้นทางที่มีข้อมูล
      if (customerShipments.isNotEmpty) {
        routeGroups[routeCode] = {
          'routeName': _routeNames[routeCode] ?? routeCode,
          'customers': customerShipments,
          'isMainRoute': routeCode == _selectedRouteCode,
        };
      }
    }

    print('🎯 Final route groups with pending shipments: ${routeGroups.length}');

    // If no unscanned shipments left, show completion message
    if (routeGroups.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.5,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 80,
                    color: Colors.green.withOpacity(0.7),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'เสร็จสิ้นแล้ว!',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white.withOpacity(0.8),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ทุกรายการได้บันทึกลงระบบเรียบร้อยแล้ว',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withOpacity(0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '⬇️ ลากลงเพื่อรีเฟรช',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // สร้าง allShipments สำหรับ Save Button
    final allShipments = <Map<String, dynamic>>[];
    for (final routeGroup in routeGroups.values) {
      final customers = routeGroup['customers'] as Map<String, Map<String, dynamic>>;
      for (final customerData in customers.values) {
        final pickup = customerData['pickup'] as Pickup;
        final shipments = customerData['shipments'] as List<Map<String, dynamic>>;
        
        final actuallyScannedShipments = <Map<String, dynamic>>[];
        for (final shipment in shipments) {
          final shipmentNo = shipment['shipmentNo'];
          final isActuallyScanned = _scannedItems.containsKey(shipmentNo) && 
                                   _scannedItems[shipmentNo] == true;
          final isActuallySaved = _savedShipments.contains(shipmentNo);
          
          if (isActuallyScanned && !isActuallySaved) {
            actuallyScannedShipments.add({
              'shipmentNo': shipmentNo,
              'isScanned': true,
              'isSaved': isActuallySaved,
            });
          }
        }
        
        final totalShipments = shipments.length;
        final scannedCount = actuallyScannedShipments.length;
        final isFullyScanned = scannedCount == totalShipments && totalShipments > 0;
        
        for (final shipment in actuallyScannedShipments) {
          allShipments.add({
            'shipmentNo': shipment['shipmentNo'],
            'pickup': pickup,
            'isScanned': true,
            'isSaved': shipment['isSaved'],
            'isFullyScanned': isFullyScanned,
          });
        }
      }
    }

    // ✅ แยกกลุ่มร้านทั้งหมดออกเป็น 2 กลุ่มใหญ่: รอสแกน และ สแกนครบ
    final incompleteRouteCustomers = <Map<String, dynamic>>[];
    final completeRouteCustomers = <Map<String, dynamic>>[];

    // เรียงเส้นทาง: เส้นทางหลักก่อน แล้วเส้นทางรอง
    final sortedRouteEntries = routeGroups.entries.toList()
      ..sort((a, b) {
        final aIsMain = a.value['isMainRoute'] as bool;
        final bIsMain = b.value['isMainRoute'] as bool;
        
        if (aIsMain && !bIsMain) return -1;
        if (!aIsMain && bIsMain) return 1;
        
        return a.key.compareTo(b.key);
      });

    for (final routeEntry in sortedRouteEntries) {
      final routeCode = routeEntry.key;
      final routeGroup = routeEntry.value;
      final customers = routeGroup['customers'] as Map<String, Map<String, dynamic>>;
      final isMainRoute = routeGroup['isMainRoute'] as bool;
      final routeName = _getRouteNameFromCode(routeCode);

      // แยกลูกค้าตามสถานะการสแกน
      for (final entry in customers.entries) {
        final customerData = entry.value;
        final isFullyScanned = customerData['isFullyScanned'] as bool;

        final customerWithRouteInfo = {
          ...customerData,
          'routeCode': routeCode,
          'routeName': routeName,
          'isMainRoute': isMainRoute,
        };

        if (isFullyScanned) {
          completeRouteCustomers.add(customerWithRouteInfo);
        } else {
          incompleteRouteCustomers.add(customerWithRouteInfo);
        }
      }
    }

    print('📊 Total incomplete customers: ${incompleteRouteCustomers.length}');
    print('📊 Total complete customers: ${completeRouteCustomers.length}');

    return Column(
      children: [
        Flexible(
          child: ListView(
            padding: DesignSystem.responsivePadding(context, all: 16),
            children: [
              // ✅ Section 1: รอสแกนทั้งหมด (ทุกเส้นทาง)
              if (incompleteRouteCustomers.isNotEmpty) ...[
                // Header สำหรับรายการรอสแกน
                Container(
                  padding: DesignSystem.responsiveSymmetric(context, horizontal: 16, vertical: 12),
                  margin: DesignSystem.responsivePadding(context, bottom: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.orange.withOpacity(0.3),
                        Colors.orange.withOpacity(0.1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                    ),
                    border: Border.all(
                      color: Colors.orange.withOpacity(0.5),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.pending_actions,
                        color: Colors.orange,
                        size: DesignSystem.responsiveIconSize(context, 24, minSize: 18, maxSize: 36),
                      ),
                      context.widthBox(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'รอสแกน',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Text(
                              '${incompleteRouteCustomers.length} ร้าน (ทุกเส้นทาง)',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.orange.withOpacity(0.8),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: DesignSystem.responsiveSymmetric(context, horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(
                            DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                          ),
                        ),
                        child: Text(
                          '${incompleteRouteCustomers.length}',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),

                // รายการร้านรอสแกน (แยกตามเส้นทาง)
                ..._buildGroupedCustomersByRoute(incompleteRouteCustomers, isComplete: false),
                
                context.heightBox(24),
              ],

              // ✅ Section 2: สแกนครบแล้วทั้งหมด (ทุกเส้นทาง)
              if (completeRouteCustomers.isNotEmpty) ...[
                // Header สำหรับรายการสแกนครบ
                Container(
                  padding: DesignSystem.responsiveSymmetric(context, horizontal: 16, vertical: 12),
                  margin: DesignSystem.responsivePadding(context, bottom: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.green.withOpacity(0.3),
                        Colors.green.withOpacity(0.1),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                    ),
                    border: Border.all(
                      color: Colors.green.withOpacity(0.5),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: DesignSystem.responsiveIconSize(context, 24, minSize: 18, maxSize: 36),
                      ),
                      context.widthBox(12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'สแกนครบแล้ว',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            Text(
                              '${completeRouteCustomers.length} ร้าน (ทุกเส้นทาง)',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.green.withOpacity(0.8),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: DesignSystem.responsiveSymmetric(context, horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(
                            DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                          ),
                        ),
                        child: Text(
                          '${completeRouteCustomers.length}',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),

                // รายการร้านสแกนครบ (แยกตามเส้นทาง)
                ..._buildGroupedCustomersByRoute(completeRouteCustomers, isComplete: true),
              ],
              
              // ข้อความแนะนำ Pull-to-Refresh ที่ด้านล่าง
              context.heightBox(24),
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.refresh,
                      size: DesignSystem.responsiveIconSize(context, 32, minSize: 24, maxSize: 48),
                      color: Colors.white.withOpacity(0.3),
                    ),
                    context.heightBox(8),
                    Text(
                      '⬇️ ลากลงเพื่อรีเฟรชข้อมูล',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withOpacity(0.4),
                          ),
                    ),
                  ],
                ),
              ),
              context.heightBox(24),
            ],
          ),
        ),

        // Save Button Section
        if (_scannedItems.values.any((scanned) => scanned)) ...[
          Container(
            width: double.infinity,
            padding: DesignSystem.responsivePadding(context, all: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.2), width: 1),
              ),
            ),
            child: _buildSaveButton(allShipments),
          ),
        ],
      ],
    );
  }

  // ✅ ฟังก์ชันสร้างรายการลูกค้าที่จัดกลุ่มตามเส้นทาง
  List<Widget> _buildGroupedCustomersByRoute(
    List<Map<String, dynamic>> customers,
    {required bool isComplete}
  ) {
    if (customers.isEmpty) return [];

    // จัดกลุ่มตามเส้นทาง
    final routeGroups = <String, List<Map<String, dynamic>>>{};
    
    for (final customer in customers) {
      final routeCode = customer['routeCode'] as String;
      routeGroups.putIfAbsent(routeCode, () => []);
      routeGroups[routeCode]!.add(customer);
    }

    // เรียงเส้นทาง: หลักก่อน แล้วรอง A-Z
    final sortedRoutes = routeGroups.keys.toList()
      ..sort((a, b) {
        final aIsMain = customers.any((c) => c['routeCode'] == a && c['isMainRoute'] == true);
        final bIsMain = customers.any((c) => c['routeCode'] == b && c['isMainRoute'] == true);
        
        if (aIsMain && !bIsMain) return -1;
        if (!aIsMain && bIsMain) return 1;
        
        return a.compareTo(b);
      });

    return sortedRoutes.map((routeCode) {
      final routeCustomers = routeGroups[routeCode]!;
      final firstCustomer = routeCustomers.first;
      final routeName = firstCustomer['routeName'] as String;
      final isMainRoute = firstCustomer['isMainRoute'] as bool;

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Route Badge
            Container(
              padding: DesignSystem.responsiveSymmetric(context, horizontal: 12, vertical: 8),
              margin: DesignSystem.responsivePadding(context, bottom: 12),
              decoration: BoxDecoration(
                color: isMainRoute
                    ? Colors.blue.withOpacity(0.15)
                    : Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                border: Border.all(
                  color: isMainRoute
                      ? Colors.blue.withOpacity(0.3)
                      : Colors.orange.withOpacity(0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isMainRoute ? Icons.star : Icons.route,
                    color: isMainRoute ? Colors.blue : Colors.orange,
                    size: DesignSystem.responsiveIconSize(context, 16, minSize: 14, maxSize: 24),
                  ),
                  context.widthBox(8),
                  Text(
                    routeName,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  context.widthBox(8),
                  Container(
                    padding: DesignSystem.responsiveSymmetric(context, horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: isMainRoute
                          ? Colors.blue.withOpacity(0.3)
                          : Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.responsiveRadius(context, DesignSystem.radiusSmall),
                      ),
                    ),
                    child: Text(
                      '${routeCustomers.length}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: isMainRoute ? Colors.blue : Colors.orange,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ],
              ),
            ),

            // ลูกค้าในเส้นทางนี้
            ...routeCustomers.map((customerData) {
              return _buildCustomerCard(customerData, isComplete: isComplete);
            }).toList(),
          ],
        ),
      );
    }).toList();
  }

  // ✅ ฟังก์ชันสร้าง Customer Card
  Widget _buildCustomerCard(
    Map<String, dynamic> customerData,
    {required bool isComplete}
  ) {
    final pickup = customerData['pickup'] as Pickup;
    final shipments = customerData['shipments'] as List<Map<String, dynamic>>;
    final scannedCount = customerData['scannedCount'] as int;
    final totalCount = customerData['totalCount'] as int;
    final hiddenCount = customerData['hiddenCount'] as int? ?? 0; // ✅ เพิ่มตัวแปร hiddenCount
    final isMainRoute = customerData['isMainRoute'] as bool;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isComplete
            ? Colors.green.withOpacity(0.05)
            : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(
          DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
        ),
        border: Border.all(
          color: isComplete
              ? Colors.green.withOpacity(0.3)
              : Colors.white.withOpacity(0.2),
          width: isComplete ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Customer Header
          Container(
            padding: DesignSystem.responsivePadding(context, all: 16),
            decoration: BoxDecoration(
              color: isComplete
                  ? Colors.green.withOpacity(0.1)
                  : (isMainRoute ? Colors.blue : Colors.orange).withOpacity(0.1),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                ),
                topRight: Radius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                ),
              ),
              border: Border(
                bottom: BorderSide(
                  color: isComplete
                      ? Colors.green.withOpacity(0.2)
                      : Colors.white.withOpacity(0.2),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                // Customer Icon
                Container(
                  width: DesignSystem.responsiveSpacing(context, 40, minSpacing: 40, maxSpacing: 72),
                  height: DesignSystem.responsiveSpacing(context, 40, minSpacing: 40, maxSpacing: 72),
                  decoration: BoxDecoration(
                    color: isComplete
                        ? Colors.green.withOpacity(0.2)
                        : (isMainRoute ? Colors.blue : Colors.orange).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                    ),
                    border: Border.all(
                      color: isComplete
                          ? Colors.green.withOpacity(0.5)
                          : (isMainRoute ? Colors.blue : Colors.orange).withOpacity(0.5),
                      width: 2,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                    ),
                    child: pickup.memImg.isNotEmpty
                        ? Image.network(
                            pickup.memImg,
                            width: DesignSystem.responsiveSpacing(context, 40, minSpacing: 24, maxSpacing: 52),
                            height: DesignSystem.responsiveSpacing(context, 40, minSpacing: 24, maxSpacing: 52),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.store,
                                color: isComplete
                                    ? Colors.green
                                    : (isMainRoute ? Colors.blue : Colors.orange),
                                size: DesignSystem.responsiveIconSize(context, 24, minSize: 18, maxSize: 36),
                              );
                            },
                          )
                        : Icon(
                            Icons.store,
                            color: isComplete
                                ? Colors.green
                                : (isMainRoute ? Colors.blue : Colors.orange),
                            size: DesignSystem.responsiveIconSize(context, 24, minSize: 18, maxSize: 36),
                          ),
                  ),
                ),
                context.widthBox(12),
                
                // Customer Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pickup.memName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'รหัส: ${pickup.memCode}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withOpacity(0.7),
                            ),
                      ),
                    ],
                  ),
                ),
                
                // Progress Badge
                Container(
                  padding: DesignSystem.responsiveSymmetric(context, horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isComplete
                        ? Colors.green.withOpacity(0.2)
                        : Colors.orange.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                    ),
                    border: Border.all(
                      color: isComplete
                          ? Colors.green.withOpacity(0.5)
                          : Colors.orange.withOpacity(0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isComplete ? Icons.check_circle : Icons.pending,
                        size: DesignSystem.responsiveIconSize(context, 14, minSize: 12, maxSize: 20),
                        color: isComplete ? Colors.green : Colors.orange,
                      ),
                      context.widthBox(4),
                      Text(
                        '$scannedCount/$totalCount',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: isComplete ? Colors.green : Colors.orange,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          // Shipments List
          Padding(
            padding: DesignSystem.responsivePadding(context, all: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ✅ แสดงข้อความว่ามี shipment เก่าที่บันทึกแล้ว
                if (hiddenCount > 0) ...[
                  Container(
                    padding: DesignSystem.responsivePadding(context, all: 8),
                    margin: DesignSystem.responsivePadding(context, bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                      ),
                      border: Border.all(
                        color: Colors.blue.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.blue,
                          size: DesignSystem.responsiveIconSize(context, 16, minSize: 14, maxSize: 24),
                        ),
                        context.widthBox(8),
                        Expanded(
                          child: Text(
                            'มี Shipment เก่า $hiddenCount รายการที่บันทึกลงระบบแล้ว',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.blue,
                                ),
                          ),
                        ),
                        Icon(
                          Icons.check_circle,
                          color: Colors.green,
                          size: DesignSystem.responsiveIconSize(context, 14, minSize: 12, maxSize: 20),
                        ),
                      ],
                    ),
                  ),
                ],
                ...shipments.map((shipment) {
                final shipmentNo = shipment['shipmentNo'];
                final isActuallyScanned = _scannedItems.containsKey(shipmentNo) && 
                                         _scannedItems[shipmentNo] == true;
                final isActuallySaved = _savedShipments.contains(shipmentNo);
                final shouldShowAsScanned = isActuallyScanned && !isActuallySaved;
                
                return Container(
                  margin: DesignSystem.responsivePadding(context, bottom: 8),
                  padding: DesignSystem.responsivePadding(context, all: 12),
                  decoration: BoxDecoration(
                    color: shouldShowAsScanned
                        ? Colors.green.withOpacity(0.1)
                        : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                    ),
                    border: Border.all(
                      color: shouldShowAsScanned
                          ? Colors.green.withOpacity(0.3)
                          : Colors.white.withOpacity(0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        shouldShowAsScanned
                            ? Icons.check_circle
                            : Icons.qr_code_scanner,
                        color: shouldShowAsScanned
                            ? Colors.green
                            : Colors.white.withOpacity(0.7),
                        size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                      ),
                      context.widthBox(12),
                      Expanded(
                        child: Text(
                          shipmentNo,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: shouldShowAsScanned
                                    ? Colors.green
                                    : Colors.white.withOpacity(0.9),
                                fontWeight: shouldShowAsScanned
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                        ),
                      ),
                      if (shouldShowAsScanned)
                        Container(
                          padding: DesignSystem.responsiveSymmetric(context, horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(
                              DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                            ),
                          ),
                          child: const Text(
                            'สแกนแล้ว',
                            style: TextStyle(
                              color: Colors.green,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ดึงรายชื่อพนักงานที่มีเส้นทางตรงกันจาก vehicle_selections (ปรับปรุงให้ประหยัด Firebase reads)
  Future<List<String>> _getActiveEmployeesFromFirebase() async {
    try {
      print('🔍 Getting employees with MATCHING routes from vehicle_selections...');
      final employeeIds = <String>{};
      
      // ดึงเส้นทางที่ตัวเองเลือก (หลัก + รอง)
      final myUserId = widget.member.id;
      final myRouteCodes = await _selectionService.getAllSelectedRouteCodes(myUserId);
      
      print('📍 My selected routes: ${myRouteCodes.join(", ")}');
      print('🔍 Scanning vehicle_selections for employees with matching routes...');
      
      // ✅ สแกนเฉพาะพนักงานที่มีเส้นทางเหมือนกัน
      try {
        final selectionsSnapshot = await FirebaseFirestore.instance
            .collection('vehicle_selections')
            .get()
            .timeout(Duration(seconds: 5));
        
        print('📊 Total vehicle_selections documents: ${selectionsSnapshot.docs.length}');
        
        for (final doc in selectionsSnapshot.docs) {
          final userId = doc.id;
          
          // ข้ามตัวเอง
          if (userId == myUserId) continue;
          
          // ตรวจสอบว่าเป็นรหัสพนักงานที่ถูกต้อง (ตัวเลข 4 หลัก)
          if (!RegExp(r'^\d{4}$').hasMatch(userId)) continue;
          
          try {
            // ดึงเส้นทางของพนักงานคนนี้
            final employeeRouteCodes = await _selectionService.getAllSelectedRouteCodes(userId);
            
            // ✅ เช็คว่ามีเส้นทางที่ตรงกันหรือไม่
            final hasMatchingRoute = employeeRouteCodes.any((route) => myRouteCodes.contains(route));
            
            if (hasMatchingRoute) {
              employeeIds.add(userId);
              print('✅ Employee $userId has matching route(s): ${employeeRouteCodes.where((r) => myRouteCodes.contains(r)).join(", ")}');
            } else {
              print('⏭️ Skipped $userId: no matching routes (has: ${employeeRouteCodes.join(", ")})');
            }
            
          } catch (e) {
            print('⚠️ Error checking routes for employee $userId: $e');
          }
        }
        
        print('✅ Found ${employeeIds.length} employees with matching routes');
        
      } catch (e) {
        print('⚠️ Vehicle selections scan failed: $e');
      }
      
      // Sort และแสดงผล
      final result = employeeIds.toList()..sort();
      
      print('📊 ═══════════════════════════════════════════════════');
      print('📊 FINAL RESULT: Employees with matching routes');
      print('� My routes: ${myRouteCodes.join(", ")}');
      print('📊 Matching employees: ${result.length}');
      if (result.isNotEmpty) {
        print('👥 Employee IDs: ${result.join(", ")}');
      } else {
        print('⚠️ NO MATCHING EMPLOYEES FOUND');
      }
      print('📊 ═══════════════════════════════════════════════════');
      
      return result;
      
    } catch (e) {
      print('❌ Error getting active employees (dynamic): $e');
      // Fallback: ใช้เฉพาะพนักงานตัวเอง
      return [widget.member.id];
    }
  }

  // โหลดข้อมูลที่บันทึกแล้วจากเส้นทางรอง เพื่อซ่อนจากการแสดงผล
  Future<void> _loadCrossRouteShippedData() async {
    try {
      print('🔍 Loading cross-route shipped data to hide from display...');
      
      final now = DateTime.now();
      final yesterday = now.subtract(Duration(days: 1));
      
      final dateKeys = [
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}',
      ];
      
      // ดึงรายการพนักงานที่ใช้งานอยู่
      final employeeIds = await _getActiveEmployeesFromFirebase();
      print('👥 Checking cross-route data for ${employeeIds.length} employees');
      
      int crossRouteShippedItems = 0;
      
      // ✅ ตรวจสอบข้อมูลที่บันทึกแล้วจากทุกพนักงาน (ไม่จำกัดจำนวน)
      print('👥 Scanning shipped data from ALL ${employeeIds.length} employees (including self for sub-routes)...');
      
      for (final employeeId in employeeIds) {
        // ✅ ไม่ข้ามตัวเอง - เพื่อโหลดข้อมูลที่บันทึกในเส้นทางรอง
        final isSelf = employeeId == widget.member.id;
        print('🔍 Checking shipped data for employee: $employeeId${isSelf ? " (self - checking sub-routes)" : ""}');
        
        for (final dateKey in dateKeys) {
          // สแกนข้อมูลทุกลูกค้าในรายการปัจจุบัน
          final allPickupsToCheck = [..._goodsPickups, ..._invoicesPickups];
          print('📦 Checking ${allPickupsToCheck.length} pickups for employee $employeeId on $dateKey');
          
          for (final pickup in allPickupsToCheck) {
            try {
              final shippedData = await _loadCrossRouteShippedDataForPickup(
                employeeId, 
                dateKey, 
                pickup
              );
              
              if (shippedData != null) {
                final scannedShipments = shippedData['scannedShipments'] as List<String>;
                final fromEmployeeId = shippedData['employeeId'] as String;
                final fromRouteCode = shippedData['routeCode'] as String;
                
                // ✅ ซ่อนข้อมูลทั้งหมดที่บันทึกแล้ว (ไม่ว่าจะเป็นเส้นทางหลักหรือรอง, ตัวเองหรือคนอื่น)
                final isFromSelf = fromEmployeeId == widget.member.id;
                
                print('📦 Found shipped data:');
                print('   - Employee: $fromEmployeeId${isFromSelf ? " (self)" : " (other)"}');
                print('   - Customer: ${pickup.memCode}');
                print('   - Route: $fromRouteCode');
                print('   - Shipments: ${scannedShipments.join(", ")}');
                
                // ✅ เพิ่มรายการที่บันทึกแล้วลงใน _savedShipments เพื่อซ่อนจากการแสดงผล
                for (final shipment in scannedShipments) {
                  // ✅ ตรวจสอบว่า shipment นี้มีอยู่ในข้อมูล pickup ปัจจุบันหรือไม่
                  final existsInCurrentData = _pickupData.any((p) {
                    final numbers = _splitShipmentNumbers(p.shipmentNo);
                    return numbers.contains(shipment);
                  });
                  
                  if (existsInCurrentData && !_savedShipments.contains(shipment)) {
                    _savedShipments.add(shipment);
                    crossRouteShippedItems++;
                    print('🏷️ Hidden: $shipment (from ${isFromSelf ? "self" : "employee $fromEmployeeId"} route $fromRouteCode)');
                  } else if (!existsInCurrentData) {
                    print('⚠️ Skipped: $shipment (not in current data)');
                  } else {
                    print('⏭️ Skipped: $shipment (already hidden)');
                  }
                }
              }
            } catch (e) {
              print('⚠️ Error checking pickup ${pickup.memCode} for employee $employeeId: $e');
              continue;
            }
          }
        }
      }
      
      print('🔒 Total cross-route items hidden from display: $crossRouteShippedItems');
      print('📋 Updated _savedShipments: ${_savedShipments.length} items');
      
      // นับจำนวน pickup ที่ยังรอดำเนินการ
      final pendingPickupsCount = _pickupData.where((p) {
        final shipmentNumbers = _splitShipmentNumbers(p.shipmentNo);
        return shipmentNumbers.any((s) => !_savedShipments.contains(s));
      }).length;
      print('🎯 Final pending pickups: $pendingPickupsCount');
      
      // บันทึกการเปลี่ยนแปลงลง SharedPreferences
      await _saveScannedDataToStorage();
      
    } catch (e) {
      print('❌ Error loading cross-route shipped data: $e');
    }
  }

  // โหลดข้อมูล shipped data ข้ามเส้นทาง สำหรับ pickup เฉพาะ
  Future<Map<String, dynamic>?> _loadCrossRouteShippedDataForPickup(
    String employeeId, 
    String dateKey, 
    Pickup pickup
  ) async {
    try {
      // ค้นหาตามโครงสร้าง Firebase ที่กำหนด
      print('🔍 Searching shipped data for ${pickup.memCode} by employee $employeeId on $dateKey');
      
      try {
        final allEmployeeRouteCodes = await _selectionService.getAllSelectedRouteCodes(employeeId);
        print('📍 Checking ${allEmployeeRouteCodes.length} routes for employee $employeeId');
        
        for (final routeCode in allEmployeeRouteCodes) {
          // ตรวจสอบทั้ง goods และ invoices
          for (final dataType in ['goods', 'invoices']) {
            try {
              final docId = '${pickup.memCode}_$dataType';
              final dataDoc = await FirebaseFirestore.instance
                  .collection('Logistics')
                  .doc('shipping')
                  .collection(employeeId)  // userId
                  .doc(dateKey)           // dateKey
                  .collection(routeCode)  // routeCode
                  .doc(docId)            // customerId_dataType
                  .get()
                  .timeout(Duration(seconds: 2));

              if (dataDoc.exists) {
                final data = dataDoc.data()!;
                final docRouteCode = data['routeCode']?.toString() ?? routeCode;
                final scannedShipments = List<String>.from(data['scannedShipments'] ?? []);
                
                if (scannedShipments.isNotEmpty) {
                  print('✅ Found shipped data: ${scannedShipments.length} $dataType shipments from route $docRouteCode');
                  return {
                    'scannedShipments': scannedShipments,
                    'employeeId': employeeId,
                    'memCode': pickup.memCode,
                    'routeCode': docRouteCode,
                  };
                }
              }
            } catch (e) {
              // ลองประเภทข้อมูลถัดไป
              continue;
            }
          }
        }
      } catch (routeError) {
        print('⚠️ Route scanning failed for employee $employeeId: $routeError');
      }
      
      return null;
    } catch (e) {
      print('❌ Error in _loadCrossRouteShippedDataForPickup: $e');
      return null;
    }
  }
}
