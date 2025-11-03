import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../../services/vehicle_selection_service.dart';
import '../../services/pickup_service.dart';
import '../../models/pickup.dart';
import '../../models/member.dart';
import '../../utils/design_system.dart';

class HomeTab extends StatefulWidget {
  final Member member;
  
  const HomeTab({super.key, required this.member});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> with WidgetsBindingObserver {
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  
  List<Pickup> _pendingPickups = [];
  Map<String, bool> _scannedItems = {};
  bool _isLoading = true;
  String? _selectedRouteCode;
  List<String> _allSelectedRouteCodes = []; // เก็บ route codes ทั้งหมด
  List<String> _allSelectedRoutes = []; // เก็บ route names ทั้งหมด
  String _statusMessage = '';
  DateTime? _lastSyncTime;
  
  // ✅ Performance optimization caches with expiry tracking
  Map<String, List<Pickup>> _pickupCache = {};
  Map<String, DateTime> _pickupCacheTime = {}; // ✅ เพิ่ม cache timestamp สำหรับ pickup
  Map<String, Set<String>> _shippedItemsCache = {}; // route -> shipped items
  Map<String, DateTime> _shippedCacheTime = {}; // cache timestamp
  
  // ✅ Cache expiry duration
  static const Duration _pickupCacheExpiry = Duration(minutes: 2);
  static const Duration _shippedCacheExpiry = Duration(minutes: 1);
  
  // ข้อมูลสถิติตามเส้นทาง
  Map<String, List<Pickup>> _pickupsByRoute = {}; // route code -> pickups
  Map<String, int> _pendingCountByRoute = {}; // route code -> pending count
  
  // แถบเลือกประเภทข้อมูล
  int _selectedTabIndex = 0; // 0 = ลังสินค้า, 1 = ใบวางบิล
  List<Pickup> _goodsPickups = []; // pickup ประเภทสินค้า (invoice=0)
  List<Pickup> _invoicesPickups = []; // pickup ประเภทใบวางบิล (invoice=1)
  Map<String, List<Pickup>> _goodsPickupsByRoute = {};
  Map<String, List<Pickup>> _invoicesPickupsByRoute = {};
  Map<String, int> _goodsPendingCountByRoute = {};
  Map<String, int> _invoicesPendingCountByRoute = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // เพิ่ม listener สำหรับการเปลี่ยนแปลงของ VehicleSelectionService
    VehicleSelectionService.addChangeListener(_onSelectionChanged);
    
    _loadPendingPickups();
  }

  @override
  void dispose() {
    // ยกเลิก async operations ที่อาจทำงานอยู่
    WidgetsBinding.instance.removeObserver(this);
    VehicleSelectionService.removeChangeListener(_onSelectionChanged);
    _clearCaches();
    super.dispose();
  }

  // ✅ ล้าง cache ทั้งหมด
  void _clearCaches() {
    _pickupCache.clear();
    _pickupCacheTime.clear(); // ✅ ล้าง timestamp ด้วย
    _shippedItemsCache.clear();
    _shippedCacheTime.clear();
    print('🗑️ All caches cleared');
  }

  // ✅ ล้าง cache เฉพาะ route
  void _clearCacheForRoute(String routeCode) {
    _pickupCache.remove(routeCode);
    _pickupCacheTime.remove(routeCode);
    _shippedItemsCache.remove(routeCode);
    _shippedCacheTime.remove(routeCode);
    print('🗑️ Cache cleared for route: $routeCode');
  }

  // ✅ ตรวจสอบว่า cache ยังใช้ได้หรือไม่
  bool _isCacheValid(String routeCode, Duration expiry) {
    final cacheTime = _pickupCacheTime[routeCode];
    if (cacheTime == null) return false;
    
    final age = DateTime.now().difference(cacheTime);
    final isValid = age < expiry;
    
    if (!isValid) {
      print('⏰ Cache expired for route $routeCode (age: ${age.inMinutes}m)');
    }
    
    return isValid;
  }

  // จัดการเมื่อมีการเปลี่ยนแปลงจาก VehicleSelectionService
  void _onSelectionChanged() {
    if (mounted) {
      print('🔄 VehicleSelection changed - refreshing Home tab data...');
      
      // ✅ ล้าง cache และรีเฟรชข้อมูลด้วย forceRefresh
      _clearCaches();
      _loadPendingPickups(forceRefresh: true);
      
      // แสดง notification ให้ผู้ใช้ทราบ
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ อัปเดตข้อมูลเส้นทางแล้ว'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // จัดการเมื่อแอปกลับมาใช้งาน (เมื่อกลับจากหน้าอื่น)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed && mounted) {
      print('🔄 App resumed - checking for route changes...');
      _checkAndRefreshIfNeeded();
    }
  }

  // ตรวจสอบและรีเฟรชข้อมูลถ้าจำเป็น
  Future<void> _checkAndRefreshIfNeeded() async {
    try {
      // ดึงเส้นทางปัจจุบันจาก VehicleSelectionService
      final userId = widget.member.id;
      final currentRouteCode = await _selectionService.getSelectedRouteCode(userId);
      final currentAllRouteCodes = await _selectionService.getAllSelectedRouteCodes(userId);
      
      // เปรียบเทียบกับเส้นทางที่โหลดไว้
      bool needsRefresh = false;
      
      if (currentRouteCode != _selectedRouteCode) {
        print('📍 Main route changed: $_selectedRouteCode → $currentRouteCode');
        needsRefresh = true;
      }
      
      if (currentAllRouteCodes.length != _allSelectedRouteCodes.length ||
          !currentAllRouteCodes.every((route) => _allSelectedRouteCodes.contains(route))) {
        print('📍 Route list changed: $_allSelectedRouteCodes → $currentAllRouteCodes');
        needsRefresh = true;
      }
      
      // รีเฟรชข้อมูลถ้ามีการเปลี่ยนแปลง
      if (needsRefresh) {
        print('🔄 Routes changed - refreshing data...');
        _clearCaches(); // ล้าง cache เพื่อให้ข้อมูลใหม่
        await _loadPendingPickups();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ อัปเดตข้อมูลเส้นทางใหม่แล้ว'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        print('✅ No route changes detected');
      }
    } catch (e) {
      print('❌ Error checking route changes: $e');
    }
  }

  // โหลดข้อมูลลูกค้าที่ยังไม่ขึ้นของ (ปรับปรุงใหม่เพื่อแสดงผลเร็วขึ้น)
  // ✅ แก้ไข _loadPendingPickups() ให้รองรับ forceRefresh
  Future<void> _loadPendingPickups({bool forceRefresh = false}) async {
    try {
      if (!mounted) return;
      
      // ✅ ถ้า forceRefresh = true ล้าง cache ทั้งหมด
      if (forceRefresh) {
        print('🔄 Force refresh requested - clearing all caches');
        _clearCaches();
      }
      
      setState(() {
        _isLoading = true;
        _pendingPickups = [];
        _scannedItems = {};
        _statusMessage = 'กำลังโหลดข้อมูล...';
      });

      // ดึงเส้นทางที่เลือก
      final userId = widget.member.id;
      _selectedRouteCode = await _selectionService.getSelectedRouteCode(userId);
      _allSelectedRouteCodes = await _selectionService.getAllSelectedRouteCodes(userId);
      _allSelectedRoutes = await _selectionService.getAllSelectedRoutes(userId);
      
      print('🎯 User: $userId, Routes: $_allSelectedRouteCodes');

      if (_allSelectedRouteCodes.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _statusMessage = 'กรุณาเลือกเส้นทางจากหน้า Vehicle Selection ก่อน';
          });
        }
        return;
      }

      // Step 1: โหลดข้อมูล pickup เร็วๆ ก่อน (ใช้ forceRefresh flag)
      if (mounted) {
        setState(() {
          _statusMessage = 'กำลังโหลดรายการลูกค้า...';
        });
      }
      
      final allPickups = <Pickup>[];
      for (final routeCode in _allSelectedRouteCodes) {
        final routePickups = await _getPickupsFromFirebase(routeCode, forceRefresh: forceRefresh);
        allPickups.addAll(routePickups);
        print('📦 Route $routeCode: ${routePickups.length} pickups');
      }
      
      print('📦 Total pickups loaded: ${allPickups.length}');

      if (allPickups.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _statusMessage = 'ไม่พบข้อมูลในเส้นทางที่เลือก';
            _pendingPickups = [];
          });
        }
        return;
      }

      // Step 2: แสดงรายการทั้งหมดก่อน (ไม่กรอง)
      if (mounted) {
        setState(() {
          _statusMessage = 'โหลดข้อมูลสำเร็จ - กำลังตรวจสอบสถานะ...';
          _pendingPickups = allPickups; // แสดงทั้งหมดก่อน
        });
      }

      // Step 3: โหลดข้อมูลการสแกนแบบ background
      print('💾 Loading scanned data in background...');
      await _loadScannedDataFromStorage();
      
      // Step 4: กรองข้อมูลและอัปเดตแสดงผล
      final pendingPickups = allPickups.where((pickup) {
        final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
        final hasUnscannedShipments = shipmentNumbers.any(
          (shipmentNo) => _scannedItems[shipmentNo] != true,
        );
        return hasUnscannedShipments;
      }).toList();

      // จัดกลุ่มข้อมูลตามเส้นทาง
      _organizePickupsByRoute(pendingPickups);

      print('🎯 Final pending pickups: ${pendingPickups.length}');
      
      if (mounted) {
        setState(() {
          _pendingPickups = pendingPickups;
          _statusMessage = pendingPickups.isEmpty 
              ? 'ไม่มีลูกค้าที่ต้องขึ้นของ (ทุกรายการขึ้นของแล้ว)' 
              : 'พร้อมใช้งาน - ${pendingPickups.length} รายการ';
          _isLoading = false;
        });
      }

      // Step 5: โหลดข้อมูล shipped data แบบ background (ไม่ block UI)
      _loadBackgroundShippedData(allPickups, forceRefresh: forceRefresh);
      
    } catch (e) {
      print('❌ Error loading pending pickups: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = 'เกิดข้อผิดพลาด: ${e.toString()}';
          _pendingPickups = [];
        });
      }
    }
  }

  // ✅ แก้ไข _loadBackgroundShippedData() ให้รองรับ forceRefresh
  Future<void> _loadBackgroundShippedData(List<Pickup> allPickups, {bool forceRefresh = false}) async {
    try {
      print('🔄 Background loading shipped data (forceRefresh=$forceRefresh)...');
      
      // ✅ ถ้า forceRefresh = true ล้าง shipped cache
      if (forceRefresh) {
        print('🗑️ Clearing shipped caches');
        _shippedItemsCache.clear();
        _shippedCacheTime.clear();
      }
      
      // Step 1: โหลดข้อมูลของตัวเอง (เร็ว)
      for (final routeCode in _allSelectedRouteCodes) {
        try {
          await _loadShippedDataFromFirebaseFast(routeCode, allPickups, forceRefresh: forceRefresh)
              .timeout(Duration(seconds: 3));
        } catch (e) {
          print('⚠️ Background load timeout for route $routeCode');
          continue;
        }
      }
      
      // Step 2: โหลดข้อมูล cross-route จากทุกพนักงาน (ช้ากว่า แต่สำคัญ)
      try {
        await _loadCrossRouteShippedData(allPickups)
            .timeout(Duration(seconds: 15));
      } catch (e) {
        print('⚠️ Cross-route load timeout: $e');
      }
      
      // อัปเดตการแสดงผลหลังโหลดเสร็จ
      if (mounted) {
        final pendingPickups = allPickups.where((pickup) {
          final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
          final hasUnscannedShipments = shipmentNumbers.any(
            (shipmentNo) => _scannedItems[shipmentNo] != true,
          );
          return hasUnscannedShipments;
        }).toList();

        _organizePickupsByRoute(pendingPickups);
        
        setState(() {
          _pendingPickups = pendingPickups;
          _statusMessage = pendingPickups.isEmpty 
              ? 'ไม่มีลูกค้าที่ต้องขึ้นของ (ทุกรายการขึ้นของแล้ว)' 
              : 'พร้อมใช้งาน - ${pendingPickups.length} รายการ';
        });
        
        print('🎯 Background update: ${pendingPickups.length} pending pickups');
        print('🔒 Total hidden items: ${_scannedItems.length}');
      }
    } catch (e) {
      print('❌ Background shipped data loading error: $e');
    }
  }

  // จัดกลุ่มข้อมูลตามเส้นทาง
  void _organizePickupsByRoute(List<Pickup> pendingPickups) {
    _pickupsByRoute.clear();
    _pendingCountByRoute.clear();
    _goodsPickupsByRoute.clear();
    _invoicesPickupsByRoute.clear();
    _goodsPendingCountByRoute.clear();
    _invoicesPendingCountByRoute.clear();
    
    // แยกข้อมูลตามประเภท
    _goodsPickups = pendingPickups.where((p) => p.invoice == 0).toList();
    _invoicesPickups = pendingPickups.where((p) => p.invoice == 1).toList();
    
    print('📊 Separated pickups: ${_goodsPickups.length} goods, ${_invoicesPickups.length} invoices');
    
    // จัดกลุ่มตามเส้นทางสำหรับทั้งหมด
    for (final pickup in pendingPickups) {
      // หาเส้นทางที่ลูกค้านี้มาจาก
      String? pickupRouteCode;
      for (final routeCode in _allSelectedRouteCodes) {
        final routePickups = _pickupCache[routeCode] ?? [];
        if (routePickups.any((p) => p.memCode == pickup.memCode)) {
          pickupRouteCode = routeCode;
          break;
        }
      }
      
      if (pickupRouteCode != null) {
        // จัดกลุ่มรวม
        if (!_pickupsByRoute.containsKey(pickupRouteCode)) {
          _pickupsByRoute[pickupRouteCode] = [];
          _pendingCountByRoute[pickupRouteCode] = 0;
        }
        _pickupsByRoute[pickupRouteCode]!.add(pickup);
        _pendingCountByRoute[pickupRouteCode] = 
            (_pendingCountByRoute[pickupRouteCode] ?? 0) + _countPendingShipments(pickup);
        
        // จัดกลุ่มตามประเภทสินค้า
        if (pickup.invoice == 0) {
          if (!_goodsPickupsByRoute.containsKey(pickupRouteCode)) {
            _goodsPickupsByRoute[pickupRouteCode] = [];
            _goodsPendingCountByRoute[pickupRouteCode] = 0;
          }
          _goodsPickupsByRoute[pickupRouteCode]!.add(pickup);
          _goodsPendingCountByRoute[pickupRouteCode] = 
              (_goodsPendingCountByRoute[pickupRouteCode] ?? 0) + _countPendingShipments(pickup);
        }
        
        // จัดกลุ่มตามประเภทใบวางบิล
        if (pickup.invoice == 1) {
          if (!_invoicesPickupsByRoute.containsKey(pickupRouteCode)) {
            _invoicesPickupsByRoute[pickupRouteCode] = [];
            _invoicesPendingCountByRoute[pickupRouteCode] = 0;
          }
          _invoicesPickupsByRoute[pickupRouteCode]!.add(pickup);
          _invoicesPendingCountByRoute[pickupRouteCode] = 
              (_invoicesPendingCountByRoute[pickupRouteCode] ?? 0) + _countPendingShipments(pickup);
        }
      }
    }
    
    print('📋 Organized pickups by route: ${_pickupsByRoute.keys.toList()}');
    print('📦 Goods routes: ${_goodsPickupsByRoute.keys.toList()}');
    print('🧾 Invoices routes: ${_invoicesPickupsByRoute.keys.toList()}');
    for (final entry in _pendingCountByRoute.entries) {
      final goodsCount = _goodsPendingCountByRoute[entry.key] ?? 0;
      final invoicesCount = _invoicesPendingCountByRoute[entry.key] ?? 0;
      print('📦 Route ${entry.key}: ${entry.value} total (${goodsCount} goods, ${invoicesCount} invoices)');
    }
  }

  // หาชื่อเส้นทางจาก route code
  String _getRouteNameFromCode(String routeCode) {
    final index = _allSelectedRouteCodes.indexOf(routeCode);
    if (index >= 0 && index < _allSelectedRoutes.length) {
      return _allSelectedRoutes[index];
    }
    return routeCode; // fallback ใช้ route code ถ้าไม่มีชื่อ
  }

  // ดึงข้อมูล pickup จาก Firebase แบบเร็ว (ปรับปรุงตาม pickup_tab)
  // ✅ แก้ไข _getPickupsFromFirebase() ให้ตรวจสอบ cache expiry
  Future<List<Pickup>> _getPickupsFromFirebase(String routeCode, {bool forceRefresh = false}) async {
    try {
      // ✅ ถ้า forceRefresh = true ล้าง cache ของ route นี้
      if (forceRefresh) {
        print('🔄 Force refresh: Invalidating cache for $routeCode');
        _clearCacheForRoute(routeCode);
      }
      
      // ✅ ตรวจสอบ cache ที่ยังใช้ได้
      if (_pickupCache.containsKey(routeCode) && _isCacheValid(routeCode, _pickupCacheExpiry)) {
        final age = DateTime.now().difference(_pickupCacheTime[routeCode]!);
        print('📋 Using valid cached pickups for route: $routeCode (age: ${age.inSeconds}s)');
        return _pickupCache[routeCode]!;
      }
      
      // ✅ Cache หมดอายุหรือไม่มี - ดึงข้อมูลใหม่
      print('🔄 Cache expired or missing for $routeCode - fetching fresh data');
      
      final now = DateTime.now();
      final yesterday = now.subtract(Duration(days: 1));
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final yesterdayKey = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      
      print('� Fast loading pickups for route $routeCode (dates: $todayKey, $yesterdayKey)');
      
      final allPickups = <Pickup>[];
      
      // ดึงข้อมูลแบบ parallel เพื่อความเร็ว
      final futures = <Future<void>>[];
      
      // Goods collection (invoice=0)
      futures.add(_loadDataTypeFromFirebase(routeCode, 'goods', [todayKey, yesterdayKey], allPickups));
      
      // Invoices collection (invoice=1)  
      futures.add(_loadDataTypeFromFirebase(routeCode, 'invoices', [todayKey, yesterdayKey], allPickups));
      
      // รอให้ทั้งสองประเภทโหลดเสร็จ (timeout สั้นลงเพื่อความเร็ว)
      await Future.wait(futures).timeout(Duration(seconds: 6));
      
      // ✅ บันทึกใน cache พร้อม timestamp
      _pickupCache[routeCode] = allPickups;
      _pickupCacheTime[routeCode] = DateTime.now();
      
      print('📦 Fast loaded ${allPickups.length} total pickups in route $routeCode');
      print('   - Goods: ${allPickups.where((p) => p.invoice == 0).length}');
      print('   - Invoices: ${allPickups.where((p) => p.invoice == 1).length}');
      print('   - Cached at: ${_pickupCacheTime[routeCode]}');
      
      return allPickups;
    } catch (e) {
      print('❌ Error in fast pickup loading: $e');
      return [];
    }
  }

  // โหลดข้อมูลตามประเภทแบบ async (แยกออกมาเพื่อการ parallel processing)
  Future<void> _loadDataTypeFromFirebase(
    String routeCode, 
    String dataType, 
    List<String> dateKeys, 
    List<Pickup> allPickups
  ) async {
    try {
      final invoiceType = dataType == 'goods' ? 0 : 1;
      
      for (final dateKey in dateKeys) {
        try {
          final snapshot = await FirebaseFirestore.instance
              .collection('Logistics')
              .doc('pickup')
              .collection(dateKey)
              .doc(dataType)
              .collection(routeCode)
              .get()
              .timeout(Duration(seconds: 4)); // ลด timeout เพื่อความเร็ว
              
          print('📅 $dataType ($dateKey): ${snapshot.docs.length} documents');
          
          for (final doc in snapshot.docs) {
            try {
              if (doc.id == '_metadata') continue;
              
              final data = doc.data();
              data['memCode'] = doc.id; // ใช้ document ID เป็น memCode
              data['invoice'] = invoiceType;
              data['dataType'] = dataType;
              data['sourceDate'] = dateKey;
              
              // ตรวจสอบข้อมูลที่จำเป็นแบบเร็ว
              if (doc.id.trim().isEmpty || 
                  data['memName']?.toString().trim().isEmpty == true ||
                  data['shipmentNo']?.toString().trim().isEmpty == true) {
                continue; // ข้ามข้อมูลไม่ครบ
              }
              
              final pickup = Pickup.fromFirestore(data);
              allPickups.add(pickup);
              
            } catch (e) {
              // ข้าม error เพื่อความเร็ว
              continue;
            }
          }
        } catch (e) {
          // ข้าม error วันที่เฉพาะเพื่อให้โหลดวันอื่นได้
          continue;
        }
      }
    } catch (e) {
      print('⚠️ Error loading $dataType: $e');
    }
  }

  // แยก shipment numbers
  List<String> _splitShipmentNumbers(String shipmentNo) {
    if (shipmentNo.trim().isEmpty) return [];
    return shipmentNo.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  // ซิงค์ข้อมูลจาก API (ปรับปรุงประสิทธิภาพ)
  Future<void> _syncDataFromAPI() async {
    if (_allSelectedRouteCodes.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณาเลือกเส้นทางก่อน'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    
    // ✅ ล้าง cache ก่อนซิงค์
    print('🗑️ Clearing all caches before sync');
    _clearCaches();
    
    if (mounted) {
      setState(() {
        _isLoading = true;
        _statusMessage = 'กำลังซิงค์ข้อมูลจาก API...';
      });
    }

    try {
      // สร้าง PickupService เพื่อซิงค์ข้อมูล
      final pickupService = PickupService();
      
      int successCount = 0;
      int totalRoutes = _allSelectedRouteCodes.length;
      
      // ซิงค์ข้อมูลสำหรับทุกเส้นทางที่เลือก
      for (int i = 0; i < _allSelectedRouteCodes.length; i++) {
        final routeCode = _allSelectedRouteCodes[i];
        final routeName = i < _allSelectedRoutes.length ? _allSelectedRoutes[i] : routeCode;
        
        try {
          if (mounted) {
            setState(() {
              _statusMessage = 'กำลังซิงค์เส้นทาง $routeName (${i + 1}/$totalRoutes)...';
            });
          }
          
          print('🔄 Syncing route: $routeCode ($routeName)');
          
          // ใช้ Cloud Functions ที่รองรับทั้ง invoice=0 และ invoice=1
          try {
            final result = await pickupService.syncPickupDataWithCloudFunctions(routeCode);
            if (result['success'] == true) {
              successCount++;
              print('✅ Successfully synced route via Cloud Functions: $routeCode');
              print('📊 Statistics: ${result['statistics']}');
              // ✅ ล้าง cache ของ route นี้
              _clearCacheForRoute(routeCode);
            } else {
              print('❌ Cloud Functions sync failed for $routeCode: ${result['message']}');
              // Fallback to direct sync
              await pickupService.syncPickupData(routeCode);
              successCount++;
              print('✅ Fallback sync successful for: $routeCode');
              _clearCacheForRoute(routeCode);
            }
          } catch (cloudError) {
            print('⚠️ Cloud Functions error for $routeCode: $cloudError');
            // Fallback to direct sync
            await pickupService.syncPickupData(routeCode);
            successCount++;
            print('✅ Fallback sync successful for: $routeCode');
            _clearCacheForRoute(routeCode);
          }
          
        } catch (e) {
          print('❌ Error syncing route $routeCode: $e');
          // ดำเนินต่อแม้ว่าจะมี error ในบางเส้นทาง
        }
      }
      
      if (mounted) {
        setState(() {
          _lastSyncTime = DateTime.now();
        });
        
        // แสดงผลลัพธ์การ sync
        if (successCount == totalRoutes) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ ซิงค์ข้อมูลจาก API สำเร็จ ($successCount/$totalRoutes เส้นทาง)'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        } else if (successCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('⚠️ ซิงค์บางส่วนสำเร็จ ($successCount/$totalRoutes เส้นทาง)'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ ซิงค์ข้อมูลล้มเหลวทุกเส้นทาง'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 3),
            ),
          );
        }
        
        // ✅ รีเฟรชด้วย forceRefresh
        await _loadPendingPickups(forceRefresh: true);
      }
    } catch (e) {
      print('❌ Error syncing data from API: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('⚠️ การซิงค์จาก API ล้มเหลว: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
        if (mounted) {
          setState(() {
            _isLoading = false;
            _statusMessage = 'การซิงค์ข้อมูลล้มเหลว';
          });
        }
      }
    }
  }

  // โหลดข้อมูลที่ขึ้นของแล้วแบบเร็วสูงสุด (ปรับปรุงตาม pickup_tab)
  // ✅ แก้ไข _loadShippedDataFromFirebaseFast() ให้รองรับ forceRefresh
  Future<void> _loadShippedDataFromFirebaseFast(String routeCode, List<Pickup> allPickups, {bool forceRefresh = false}) async {
    try {
      print('🚚 Ultra-fast loading shipped data for route: $routeCode (forceRefresh=$forceRefresh)');
      
      // ✅ ถ้า forceRefresh = false ตรวจสอบ cache
      if (!forceRefresh) {
        final cacheKey = routeCode;
        final cacheTime = _shippedCacheTime[cacheKey];
        if (cacheTime != null && DateTime.now().difference(cacheTime) < _shippedCacheExpiry) {
          final age = DateTime.now().difference(cacheTime);
          print('📋 Using valid shipped cache for route: $routeCode (age: ${age.inSeconds}s)');
          final cachedShipped = _shippedItemsCache[cacheKey] ?? <String>{};
          for (final shipmentNo in cachedShipped) {
            _scannedItems[shipmentNo] = true;
          }
          print('🚚 Applied ${cachedShipped.length} cached shipped items');
          return;
        }
      }
      
      // ✅ Cache หมดอายุหรือ forceRefresh - ดึงข้อมูลใหม่
      print('🔄 Fetching fresh shipped data for $routeCode');
      
      // ใช้เฉพาะวันนี้เพื่อความเร็วสูงสุด
      final now = DateTime.now();
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      
      print('🔍 Ultra-fast scan for today only: $todayKey');
      
      // ใช้รายชื่อพนักงานที่จำกัด
      final fastEmployees = [widget.member.id, '1097', '1224', '1225']; // จำกัด 4 คน
      
      print('👥 Minimal scanning from ${fastEmployees.length} employees');

      final allShippedItems = <String>{};
      
      // จำกัดการประมวลผลเพื่อความเร็วสูงสุด
      const maxPickups = 10; // จำกัด pickup
      
      final limitedPickups = allPickups.take(maxPickups).toList();
      
      // ประมวลผลแบบเร็วที่สุด (ไม่ใช้ Future.wait)
      for (final employeeId in fastEmployees) {
        for (final pickup in limitedPickups) {
          try {
            final result = await _loadShippedDataForPickupFast(employeeId, todayKey, pickup, routeCode)
                .timeout(Duration(milliseconds: 500)); // timeout สั้นมาก
            
            if (result != null) {
              final scannedShipments = result['scannedShipments'] as List<String>;
              for (final shipmentNo in scannedShipments) {
                _scannedItems[shipmentNo] = true;
                allShippedItems.add(shipmentNo);
              }
            }
          } catch (e) {
            // ข้าม error เพื่อความเร็ว
            continue;
          }
        }
      }
      
      // ✅ บันทึกใน cache พร้อม timestamp
      _shippedItemsCache[routeCode] = allShippedItems;
      _shippedCacheTime[routeCode] = DateTime.now();
      
      print('🚚 Ultra-fast scan completed: ${allShippedItems.length} shipped items');
      print('   - Cached at: ${_shippedCacheTime[routeCode]}');
      
    } catch (e) {
      print('❌ Error in ultra-fast shipped data loading: $e - continuing...');
    }
  }

  // โหลดข้อมูล shipped data แบบรวดเร็วสูงสุด
  Future<Map<String, dynamic>?> _loadShippedDataForPickupFast(
    String employeeId, 
    String dateKey, 
    Pickup pickup, 
    String routeCode
  ) async {
    try {
      // ลองเฉพาะเส้นทางปัจจุบัน (ไม่ cross-route เพื่อความเร็ว)
      final dataDoc = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('shipping')
          .collection(employeeId)
          .doc(dateKey)
          .collection(routeCode)
          .doc(pickup.memCode)
          .get()
          .timeout(Duration(seconds: 1)); // timeout สั้นมาก

      if (dataDoc.exists) {
        final data = dataDoc.data()!;
        final scannedShipments = List<String>.from(data['scannedShipments'] ?? []);
        
        if (scannedShipments.isNotEmpty) {
          return {
            'scannedShipments': scannedShipments,
            'employeeId': employeeId,
            'memCode': pickup.memCode,
            'routeCode': routeCode,
          };
        }
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }

  // ดึงรายชื่อพนักงานที่ใช้งานอยู่จาก Firebase
  Future<List<String>> _getActiveEmployeesFromFirebase() async {
    try {
      print('🔍 Getting active employees from Firebase (dynamic scan)...');
      final employeeIds = <String>{};
      
      // เพิ่มพนักงานปัจจุบันเสมอ
      employeeIds.add(widget.member.id);
      
      // สแกนจาก members collection
      try {
        print('📋 Scanning members collection...');
        final membersSnapshot = await FirebaseFirestore.instance
            .collection('members')
            .where('role', isEqualTo: 'user')
            .get()
            .timeout(Duration(seconds: 10));
            
        for (final doc in membersSnapshot.docs) {
          final memberId = doc.id;
          if (RegExp(r'^\d{4}$').hasMatch(memberId)) {
            employeeIds.add(memberId);
          }
        }
        
        print('✅ Found ${employeeIds.length} employees from members collection');
        
      } catch (e) {
        print('⚠️ Members collection query failed: $e');
      }
      
      // สแกนจาก shipping collection
      try {
        print('📋 Scanning shipping collection for active users...');
        final shippingDocs = await FirebaseFirestore.instance
            .collectionGroup('customers')
            .where('shippedAt', isGreaterThan: DateTime.now().subtract(Duration(days: 7)))
            .limit(100)
            .get()
            .timeout(Duration(seconds: 5));
        
        for (final doc in shippingDocs.docs) {
          final userId = doc.data()['userId']?.toString();
          if (userId != null && RegExp(r'^\d{4}$').hasMatch(userId)) {
            employeeIds.add(userId);
          }
        }
        
      } catch (e) {
        print('⚠️ Shipping collection scan failed: $e');
      }
      
      final result = employeeIds.toList()..sort();
      
      print('✅ Total active employees found: ${result.length}');
      print('👥 Employee IDs: ${result.take(10).join(', ')}${result.length > 10 ? '...' : ''}');
      
      if (result.length <= 1) {
        print('⚠️ No other employees found, using self only');
        return [widget.member.id];
      }
      
      return result;
      
    } catch (e) {
      print('❌ Error getting active employees: $e');
      return [widget.member.id];
    }
  }

  // โหลดข้อมูล shipped จากพนักงานทุกคน (รวมตัวเอง) เพื่อซ่อนข้อมูลข้ามเส้นทาง
  Future<void> _loadCrossRouteShippedData(List<Pickup> allPickups) async {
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
      print('👥 Scanning shipped data from ALL ${employeeIds.length} employees (including self for sub-routes)...');
      
      int crossRouteShippedItems = 0;
      
      // สแกนข้อมูลจากทุกพนักงาน (รวมตัวเอง)
      for (final employeeId in employeeIds) {
        final isSelf = employeeId == widget.member.id;
        print('🔍 Checking shipped data for employee: $employeeId${isSelf ? " (self - checking sub-routes)" : ""}');
        
        for (final dateKey in dateKeys) {
          // สแกนทุก pickup ในรายการปัจจุบัน
          for (final pickup in allPickups) {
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
                
                // ตรวจสอบว่าเป็นข้อมูลจากเส้นทางหลักหรือไม่
                final isFromSelf = fromEmployeeId == widget.member.id;
                final isFromMainRoute = fromRouteCode == _selectedRouteCode;
                
                // ซ่อนเฉพาะข้อมูลจาก:
                // 1. เส้นทางรองของตัวเอง (sub-routes)
                // 2. ข้อมูลจากพนักงานคนอื่น (ทุกเส้นทาง)
                final shouldHide = (isFromSelf && !isFromMainRoute) || !isFromSelf;
                
                if (shouldHide) {
                  print('📦 Found data to hide:');
                  print('   - Employee: $fromEmployeeId${isFromSelf ? " (self sub-route)" : ""}');
                  print('   - Customer: ${pickup.memCode}');
                  print('   - Route: $fromRouteCode${isFromMainRoute ? " (main)" : " (sub)"}');
                  print('   - Shipments: ${scannedShipments.join(", ")}');
                  
                  // เพิ่มรายการที่บันทึกแล้วลงใน _scannedItems
                  for (final shipment in scannedShipments) {
                    // ตรวจสอบว่า shipment นี้มีอยู่ในข้อมูล pickup ปัจจุบันหรือไม่
                    final existsInCurrentData = allPickups.any((p) {
                      final numbers = _splitShipmentNumbers(p.shipmentNo);
                      return numbers.contains(shipment);
                    });
                    
                    if (existsInCurrentData && _scannedItems[shipment] != true) {
                      _scannedItems[shipment] = true;
                      crossRouteShippedItems++;
                      print('🏷️ Hidden: $shipment (from ${isFromSelf ? "self" : "employee $fromEmployeeId"} route $fromRouteCode)');
                    }
                  }
                }
              }
            } catch (e) {
              // ข้าม error เพื่อความเร็ว
              continue;
            }
          }
        }
      }
      
      print('🔒 Total cross-route items hidden from display: $crossRouteShippedItems');
      print('📋 Total scanned items: ${_scannedItems.length}');
      
    } catch (e) {
      print('❌ Error loading cross-route shipped data: $e');
    }
  }

  // โหลดข้อมูล shipped data สำหรับ pickup เฉพาะ (ข้ามเส้นทาง)
  Future<Map<String, dynamic>?> _loadCrossRouteShippedDataForPickup(
    String employeeId, 
    String dateKey, 
    Pickup pickup
  ) async {
    try {
      // ลองทุกเส้นทางที่เป็นไปได้
      final routeCodesToCheck = <String>[
        ..._allSelectedRouteCodes,  // เส้นทางของตัวเอง
        // Firebase จะมีเส้นทางอื่นๆ อยู่แล้ว
      ];
      
      for (final routeCode in routeCodesToCheck) {
        try {
          // กำหนด dataType จาก invoice field
          final dataType = pickup.invoice == 0 ? 'goods' : 'invoices';
          
          final docRef = FirebaseFirestore.instance
              .collection('Logistics')
              .doc('shipping')
              .collection(employeeId)
              .doc(dateKey)
              .collection(routeCode)
              .doc('${pickup.memCode}_$dataType');
              
          final dataDoc = await docRef.get().timeout(Duration(seconds: 2));

          if (dataDoc.exists) {
            final data = dataDoc.data()!;
            final scannedShipments = List<String>.from(data['scannedShipments'] ?? []);
            
            if (scannedShipments.isNotEmpty) {
              return {
                'scannedShipments': scannedShipments,
                'employeeId': employeeId,
                'memCode': pickup.memCode,
                'routeCode': routeCode,
              };
            }
          }
        } catch (e) {
          // ข้ามไปเส้นทางถัดไป
          continue;
        }
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }

  // รีเซ็ตและโหลดข้อมูลจาก SharedPreferences
  String _getScannedItemsKey(String routeCode) {
    return 'scanned_items_${widget.member.id}_$routeCode';
  }

  String _getSavedShipmentsKey(String routeCode) {
    return 'saved_shipments_${widget.member.id}_$routeCode';
  }

  // โหลดข้อมูลที่บันทึกแล้วจาก SharedPreferences แบบเร็วสูงสุด
  Future<void> _loadScannedDataFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      print('🔍 Ultra-fast loading scanned data from SharedPreferences...');
      
      int totalLoaded = 0;
      
      // โหลดข้อมูลจากทุกเส้นทางที่เลือกแบบเร็ว
      for (final routeCode in _allSelectedRouteCodes) {
        try {
          final scannedItemsKey = _getScannedItemsKey(routeCode);
          final savedShipmentsKey = _getSavedShipmentsKey(routeCode);
          
          // โหลดข้อมูลการสแกนแบบเร็ว
          final scannedItemsJson = prefs.getString(scannedItemsKey) ?? '';
          if (scannedItemsJson.isNotEmpty) {
            final scannedItems = scannedItemsJson.split(',').where((s) => s.trim().isNotEmpty);
            for (final item in scannedItems) {
              _scannedItems[item.trim()] = true;
              totalLoaded++;
            }
          }
          
          // โหลดข้อมูลที่บันทึกแล้วแบบเร็ว
          final savedShipmentsJson = prefs.getString(savedShipmentsKey) ?? '';
          if (savedShipmentsJson.isNotEmpty) {
            final savedShipments = savedShipmentsJson.split(',').where((s) => s.trim().isNotEmpty);
            for (final shipment in savedShipments) {
              _scannedItems[shipment.trim()] = true;
              totalLoaded++;
            }
          }
        } catch (e) {
          // ข้าม error เพื่อความเร็ว
          continue;
        }
      }
      
      print('✅ Ultra-fast loaded $totalLoaded items from SharedPreferences');
      
    } catch (e) {
      print('❌ Error in ultra-fast SharedPreferences loading: $e - continuing...');
    }
  }

  // นับจำนวนลังที่ยังไม่ขึ้นของ (ปรับปรุงประสิทธิภาพ)
  int _countPendingShipments(Pickup pickup) {
    final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
    return shipmentNumbers.where((shipmentNo) => _scannedItems[shipmentNo] != true).length;
  }

  // สร้างข้อความสรุปเส้นทาง
  String _buildRoutesSummary() {
    if (_allSelectedRouteCodes.isEmpty) return 'ไม่พบเส้นทางที่เลือก';
    
    final mainRouteCode = _selectedRouteCode ?? _allSelectedRouteCodes.first;
    final mainRouteName = _getRouteNameFromCode(mainRouteCode);
    
    // รวมสถิติจากทั้ง goods และ invoices
    final mainGoodsCount = _goodsPendingCountByRoute[mainRouteCode] ?? 0;
    final mainInvoicesCount = _invoicesPendingCountByRoute[mainRouteCode] ?? 0;
    final mainTotalCount = mainGoodsCount + mainInvoicesCount;
    
    if (_allSelectedRouteCodes.length == 1) {
      return 'เส้นทางหลัก: $mainRouteName (วันนี้+เมื่อวาน: สินค้า $mainGoodsCount, บิล $mainInvoicesCount, รวม $mainTotalCount)';
    }
    
    final secondaryRoutesCount = _allSelectedRouteCodes.length - 1;
    
    return 'หลัก: $mainRouteName , รอง: $secondaryRoutesCount เส้นทาง (วันนี้+เมื่อวาน)';
  }

  // ฟอร์แมตวันที่และเวลาการซิงค์
  String _formatSyncTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inMinutes < 1) {
      return 'เมื่อสักครู่';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, all: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Section
            GlassContainer(
              child: Row(
                children: [
                  Icon(
                    Icons.pending_actions,
                    size: DesignSystem.responsiveIconSize(context, 36, minSize: 24, maxSize: 52),
                    color: Colors.white,
                  ),
                  SizedBox(width: DesignSystem.responsiveSpacing(context, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'รายการที่ยังไม่ขึ้นของ',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        DesignSystemExtension(context).heightBox(4),
                        Text(
                          _isLoading 
                              ? 'กำลังโหลดข้อมูล...'
                              : _statusMessage.isNotEmpty 
                                  ? _statusMessage
                                  : _allSelectedRouteCodes.isEmpty
                                      ? 'ไม่พบเส้นทางที่เลือก'
                                      : _buildRoutesSummary(),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: _isLoading
                                ? null
                                : () => _syncDataFromAPI(),
                            icon: Icon(
                              _isLoading ? Icons.sync : Icons.cloud_sync,
                              color: _isLoading
                                  ? Colors.white.withOpacity(0.3)
                                  : Colors.green.withOpacity(0.8),
                            ),
                            tooltip: 'ซิงค์จาก API',
                          ),
                          if (_lastSyncTime != null)
                            Padding(
                              padding: DesignSystem.responsivePadding(context, top: 2),
                              child: Text(
                                _formatSyncTime(_lastSyncTime!),
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.white.withOpacity(0.6),
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                        ],
                      ),
                      
                    ],
                  ),
                ],
              ),
            ),

            DesignSystemExtension(context).heightBox(8),

            // แถบเลือกประเภทข้อมูล
            _buildDataTypeTabs(),

            DesignSystemExtension(context).heightBox(8),

            // Customer List
            Flexible(
              child: _isLoading
                  ? _buildLoadingWidget()
                  : RefreshIndicator(
                      color: Colors.white,
                      backgroundColor: Colors.blue.shade700,
                      onRefresh: () async {
                        print('🔄 Pull-to-refresh triggered with force refresh');
                        // ✅ ใช้ forceRefresh = true
                        await _loadPendingPickups(forceRefresh: true);
                      },
                      child: _allSelectedRouteCodes.isEmpty
                          ? _buildNoRouteWidget()
                          : _pendingPickups.isEmpty
                              ? _buildEmptyWidget()
                              : _buildCustomerList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // Loading Widget
  Widget _buildLoadingWidget() {
    return GlassContainer(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
            DesignSystemExtension(context).heightBox(16),
            Text(
              'กำลังโหลดข้อมูลลูกค้า',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // No Route Widget
  Widget _buildNoRouteWidget() {
    return GlassContainer(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.5,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.route_outlined,
                    size: DesignSystem.responsiveIconSize(context, 80, minSize: 56, maxSize: 120),
                    color: Colors.orange.withOpacity(0.7),
                  ),
                  DesignSystemExtension(context).heightBox(16),
                  Text(
                    'ไม่พบเส้นทางที่เลือก',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: Colors.white.withOpacity(0.8)),
                  ),
                  DesignSystemExtension(context).heightBox(8),
                  Text(
                    'กรุณาไปที่หน้า Vehicle Selection\nเพื่อเลือกเส้นทางก่อนใช้งาน',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withOpacity(0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  DesignSystemExtension(context).heightBox(24),
                  ElevatedButton.icon(
                    onPressed: () {
                      if (mounted) {
                        _loadPendingPickups();
                      }
                    },
                    icon: Icon(Icons.refresh),
                    label: Text('ลองใหม่'),
                    style: ElevatedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.orange.withOpacity(0.8),
                    ),
                  ),
                  DesignSystemExtension(context).heightBox(16),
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
      ),
    );
  }

  // Empty Widget
  Widget _buildEmptyWidget() {
    return GlassContainer(
      child: ListView(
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
                    size: DesignSystem.responsiveIconSize(context, 80, minSize: 56, maxSize: 120),
                    color: Colors.green.withOpacity(0.7),
                  ),
                  DesignSystemExtension(context).heightBox(16),
                  Text(
                    'ไม่มีรายการที่ยังไม่ขึ้นของ',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: Colors.white.withOpacity(0.8)),
                  ),
                  DesignSystemExtension(context).heightBox(8),
                  Text(
                    'ทุกรายการได้ทำการขึ้นของเรียบร้อยแล้ว',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white.withOpacity(0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  DesignSystemExtension(context).heightBox(16),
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
      ),
    );
  }

  // แถบเลือกประเภทข้อมูล
  Widget _buildDataTypeTabs() {
    return GlassContainer(
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (mounted) {
                  setState(() {
                    _selectedTabIndex = 0;
                  });
                }
              },
              child: Container(
                padding: DesignSystem.responsivePadding(context, vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 0 
                      ? Colors.blue.withOpacity(0.3)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 8)),
                  border: _selectedTabIndex == 0
                      ? Border.all(color: Colors.blue.withOpacity(0.5), width: 1)
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2,
                      color: _selectedTabIndex == 0 ? Colors.blue : Colors.white.withOpacity(0.7),
                      size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 24),
                    ),
                    SizedBox(width: DesignSystem.responsiveSpacing(context, 6, minSpacing: 4, maxSpacing: 8)),
                    Flexible(
                      child: Text(
                        'ลังสินค้า',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _selectedTabIndex == 0 ? Colors.blue : Colors.white.withOpacity(0.7),
                          fontWeight: _selectedTabIndex == 0 ? FontWeight.bold : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_goodsPickups.isNotEmpty) ...[
                      SizedBox(width: DesignSystem.responsiveSpacing(context, 4, minSpacing: 2, maxSpacing: 6)),
                      Container(
                        padding: DesignSystem.responsivePadding(context, horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _selectedTabIndex == 0 ? Colors.blue : Colors.orange,
                          borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 10)),
                        ),
                        child: Text(
                          '${_goodsPickups.length}',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (mounted) {
                  setState(() {
                    _selectedTabIndex = 1;
                  });
                }
              },
              child: Container(
                padding: DesignSystem.responsivePadding(context, vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: _selectedTabIndex == 1 
                      ? Colors.orange.withOpacity(0.3)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 8)),
                  border: _selectedTabIndex == 1
                      ? Border.all(color: Colors.orange.withOpacity(0.5), width: 1)
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.receipt_long,
                      color: _selectedTabIndex == 1 ? Colors.orange : Colors.white.withOpacity(0.7),
                      size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 24),
                    ),
                    SizedBox(width: DesignSystem.responsiveSpacing(context, 6, minSpacing: 4, maxSpacing: 8)),
                    Flexible(
                      child: Text(
                        'ใบวางบิล',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _selectedTabIndex == 1 ? Colors.orange : Colors.white.withOpacity(0.7),
                          fontWeight: _selectedTabIndex == 1 ? FontWeight.bold : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_invoicesPickups.isNotEmpty) ...[
                      SizedBox(width: DesignSystem.responsiveSpacing(context, 4, minSpacing: 2, maxSpacing: 6)),
                      Container(
                        padding: DesignSystem.responsivePadding(context, horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _selectedTabIndex == 1 ? Colors.orange : Colors.blue,
                          borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 10)),
                        ),
                        child: Text(
                          '${_invoicesPickups.length}',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Customer List Widget (แยกตามเส้นทาง)
  Widget _buildCustomerList() {
    // เลือกข้อมูลตามแถบที่เลือก
    final currentPickupsByRoute = _selectedTabIndex == 0 ? _goodsPickupsByRoute : _invoicesPickupsByRoute;
    final currentPendingCountByRoute = _selectedTabIndex == 0 ? _goodsPendingCountByRoute : _invoicesPendingCountByRoute;
    final dataTypeName = _selectedTabIndex == 0 ? 'ลังสินค้า' : 'ใบวางบิล';
    
    if (currentPickupsByRoute.isEmpty) {
      return GlassContainer(
        child: ListView(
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
                      size: 80,
                      color: Colors.blue.withOpacity(0.7),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'ไม่มีข้อมูล$dataTypeName',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(color: Colors.white.withOpacity(0.8)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'ไม่พบรายการ$dataTypeNameในเส้นทางที่เลือก',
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
        ),
      );
    }

    return GlassContainer(
      child: ListView(
        children: [
          // สร้างรายการจากทุก route
          ...currentPickupsByRoute.keys.map((routeCode) {
            final routeIndex = currentPickupsByRoute.keys.toList().indexOf(routeCode);
            final routePickups = currentPickupsByRoute[routeCode]!;
            final routeName = _getRouteNameFromCode(routeCode);
            final isMainRoute = routeCode == (_selectedRouteCode ?? _allSelectedRouteCodes.first);
            final pendingCount = currentPendingCountByRoute[routeCode] ?? 0;
          
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Route Header
              Container(
                width: double.infinity,
                padding: DesignSystem.responsivePadding(context, horizontal: 16, vertical: 12),
                margin: EdgeInsets.only(
                  bottom: DesignSystem.responsiveSpacing(context, 8),
                  top: routeIndex > 0 ? DesignSystem.responsiveSpacing(context, 16) : 0,
                ),
                decoration: BoxDecoration(
                  color: isMainRoute 
                      ? Colors.blue.withOpacity(0.15)
                      : Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 8)),
                  border: Border.all(
                    color: isMainRoute 
                        ? Colors.blue.withOpacity(0.3)
                        : Colors.orange.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isMainRoute ? Icons.star : Icons.route,
                      color: isMainRoute 
                          ? Colors.blue
                          : Colors.orange,
                      size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 26),
                    ),
                    SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMainRoute ? 'เส้นทางหลัก' : 'เส้นทางรอง',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: isMainRoute 
                                  ? Colors.blue.withOpacity(0.8)
                                  : Colors.orange.withOpacity(0.8),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            routeName,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: DesignSystem.responsivePadding(context, horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isMainRoute 
                            ? Colors.blue.withOpacity(0.2)
                            : Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 12)),
                        border: Border.all(
                          color: isMainRoute 
                              ? Colors.blue.withOpacity(0.5)
                              : Colors.orange.withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        '$pendingCount รายการ',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: isMainRoute ? Colors.blue : Colors.orange,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              
              // Customers in this route
              ...routePickups.map((pickup) {
                final pendingCount = _countPendingShipments(pickup);
                final totalCount = _splitShipmentNumbers(pickup.shipmentNo).length;
                
                return Container(
                  margin: EdgeInsets.only(
                    bottom: DesignSystem.responsiveSpacing(context, 8),
                    left: DesignSystem.responsiveSpacing(context, 8),
                    right: DesignSystem.responsiveSpacing(context, 8),
                  ),
                  child: ListTile(
                    contentPadding: DesignSystem.responsivePadding(context, horizontal: 12, vertical: 6),
                    tileColor: Colors.white.withOpacity(0.03),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 8)),
                      side: BorderSide(
                        color: Colors.white.withOpacity(0.1),
                        width: 1,
                      ),
                    ),
                    leading: Container(
                      width: DesignSystem.responsiveSpacing(context, 40),
                      height: DesignSystem.responsiveSpacing(context, 40),
                      decoration: BoxDecoration(
                        color: isMainRoute 
                            ? Colors.blue.withOpacity(0.2)
                            : Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 20)),
                        border: Border.all(
                          color: isMainRoute 
                              ? Colors.blue.withOpacity(0.5)
                              : Colors.orange.withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 20)),
                        child: pickup.memImg.isNotEmpty
                            ? Image.network(
                                pickup.memImg,
                                width: DesignSystem.responsiveSpacing(context, 40),
                                height: DesignSystem.responsiveSpacing(context, 40),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Icon(
                                    Icons.person,
                                    color: isMainRoute ? Colors.blue : Colors.orange,
                                    size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                                  );
                                },
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      value: loadingProgress.expectedTotalBytes != null
                                          ? loadingProgress.cumulativeBytesLoaded /
                                              loadingProgress.expectedTotalBytes!
                                          : null,
                                      strokeWidth: 2,
                                      color: isMainRoute ? Colors.blue : Colors.orange,
                                    ),
                                  );
                                },
                              )
                            : Icon(
                                Icons.person,
                                color: isMainRoute ? Colors.blue : Colors.orange,
                                size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                              ),
                      ),
                    ),
                    title: Text(
                      pickup.memName.isNotEmpty ? pickup.memName : 'ไม่ระบุชื่อ',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DesignSystemExtension(context).heightBox(2),
                        Text(
                          'รหัสลูกค้า: ${pickup.memCode}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white.withOpacity(0.7),
                          ),
                        ),
                        DesignSystemExtension(context).heightBox(1),
                        Text(
                          'ที่อยู่: ${pickup.memAddress.isNotEmpty ? pickup.memAddress : "ไม่ระบุ"}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white.withOpacity(0.6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    trailing: Container(
                      padding: DesignSystem.responsivePadding(context, horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 12)),
                        border: Border.all(
                          color: Colors.red.withOpacity(0.5),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$pendingCount',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                          Text(
                            'ยังไม่ขึ้น',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.red.withOpacity(0.8),
                            ),
                          ),
                          if (totalCount > pendingCount)
                            Text(
                              '(${totalCount - pendingCount}/${totalCount})',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Colors.white.withOpacity(0.6),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ],
          );
          }).toList(),
          
          // ข้อความแนะนำ Pull-to-Refresh ที่ด้านล่าง
          DesignSystemExtension(context).heightBox(24),
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.refresh,
                  size: DesignSystem.responsiveIconSize(context, 32, minSize: 24, maxSize: 48),
                  color: Colors.white.withOpacity(0.3),
                ),
                DesignSystemExtension(context).heightBox(8),
                Text(
                  '⬇️ ลากลงเพื่อรีเฟรชข้อมูล',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.4),
                  ),
                ),
              ],
            ),
          ),
          DesignSystemExtension(context).heightBox(24),
        ],
      ),
    );
  }
}
