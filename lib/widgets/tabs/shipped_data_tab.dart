import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // ✅ เพิ่ม import สำหรับ RawKeyboardListener
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mobile_scanner/mobile_scanner.dart'; // ✅ เพิ่ม import สำหรับกล้องสแกน QR
import 'package:geolocator/geolocator.dart'; // ✅ เพิ่ม import สำหรับ GPS
import 'package:http/http.dart' as http;
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../../services/vehicle_selection_service.dart';
import '../../models/member.dart';
import '../../utils/data_cache.dart';
import '../../utils/design_system.dart';

class ShippedDataTab extends StatefulWidget {
  final Member member;

  const ShippedDataTab({super.key, required this.member});

  @override
  State<ShippedDataTab> createState() => _ShippedDataTabState();
}

class _ShippedDataTabState extends State<ShippedDataTab> with TickerProviderStateMixin {
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  
  // Data - ข้อมูลที่ shipped แล้ว
  List<Map<String, dynamic>> _shippedGoodsData = []; // ข้อมูลลังสินค้าที่ shipped แล้ว
  List<Map<String, dynamic>> _shippedInvoicesData = []; // ข้อมูลใบวางบิลที่ shipped แล้ว
  
  // State
  String? _selectedRouteCode;
  List<String> _allSelectedRouteCodes = []; // ✅ เก็บทุกเส้นทาง (หลัก + รอง)
  Map<String, String> _routeNames = {}; // ✅ เก็บชื่อเส้นทาง
  bool _isLoading = true;
  String _statusMessage = '';
  
  // ✅ ป้องกันการทำงานหลัง dispose
  bool _isDisposed = false;
  
  // ✅ ป้องกันการโอนงานซ้ำ
  bool _isTransferring = false;

  // ✅ เก็บข้อมูลการสแกน shipment สำหรับการรับโอนงาน (key = customerId, value = Set<String> ของ shipment ที่สแกนแล้ว)
  final Map<String, Set<String>> _transferScanProgress = {};

  // Search functionality
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  
  // ✅ Hardware scanner support (เหมือน shipping_detail_screen.dart)
  String _scannerBuffer = '';
  Timer? _scannerTimer;
  
  // Tab management
  int _selectedTabIndex = 0; // 0 = ลังสินค้า, 1 = ใบวางบิล

  @override
  void initState() {
    super.initState();
    
    // เพิ่ม listener สำหรับการเปลี่ยนแปลงของ VehicleSelectionService
    VehicleSelectionService.addChangeListener(_onSelectionChanged);
    
    _loadInitialData();
    
    // เพิ่ม listener สำหรับ search controller
    _searchController.addListener(() {
      if (mounted && !_isDisposed) {
        setState(() {}); // เพื่อแสดง/ซ่อนปุ่ม send
      }
    });
  }

  @override
  void dispose() {
    // ✅ ตั้งค่า flag ก่อนเพื่อป้องกัน async operations
    _isDisposed = true;
    
    // ลบ listener
    VehicleSelectionService.removeChangeListener(_onSelectionChanged);
    
    // ✅ ยกเลิก scanner timer
    _scannerTimer?.cancel();
    
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  // จัดการเมื่อมีการเปลี่ยนแปลงจาก VehicleSelectionService
  void _onSelectionChanged() {
    if (mounted && !_isDisposed) {
      print('🔄 VehicleSelection changed - refreshing Shipped Data tab...');
      
      // รีเฟรชข้อมูลทั้งหมด
      _loadInitialData();
      
      // แสดง notification ให้ผู้ใช้ทราบ
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ อัปเดตข้อมูลเส้นทางโอนงานแล้ว'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // โหลดข้อมูลเริ่มต้น
  Future<void> _loadInitialData() async {
    // ✅ ตรวจสอบว่า widget ถูก dispose หรือยัง
    if (_isDisposed) {
      print('⚠️ Widget disposed, skipping initial data load');
      return;
    }
    
    setState(() {
      _isLoading = true;
      _statusMessage = 'กำลังโหลดข้อมูลลูกค้า...';
    });

    try {
      // โหลดข้อมูลเส้นทางที่เลือก
      await _loadSelectedRoute();
      
      // โหลดข้อมูลที่ shipped แล้ว
      await Future.wait([
        _loadShippedGoods(), // โหลดข้อมูลลังสินค้าที่ shipped แล้ว
        _loadShippedInvoices(), // โหลดข้อมูลใบวางบิลที่ shipped แล้ว
      ]);

    } catch (e) {
      if (mounted && !_isDisposed) {
        setState(() {
          _statusMessage = 'เกิดข้อผิดพลาด: $e';
        });
      }
      print('❌ Error loading initial data: $e');
    }

    if (mounted && !_isDisposed) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // โหลดข้อมูลเส้นทางที่เลือก (ทั้งหลักและรอง)
  Future<void> _loadSelectedRoute() async {
    if (_isDisposed) {
      print('⚠️ Widget disposed, skipping route load');
      return;
    }
    
    try {
      final userId = widget.member.id;
      
      // ✅ ดึงเส้นทางหลัก
      final mainRouteCode = await _selectionService.getSelectedRouteCode(userId);
      final mainRouteName = await _selectionService.getSelectedRoute(userId);
      
      // ✅ ดึงเส้นทางรอง
      final subRoute1Code = await _selectionService.getSelectedSubRoute1Code(userId);
      final subRoute1Name = await _selectionService.getSelectedSubRoute1(userId);
      final subRoute2Code = await _selectionService.getSelectedSubRoute2Code(userId);
      final subRoute2Name = await _selectionService.getSelectedSubRoute2(userId);
      final subRoute3Code = await _selectionService.getSelectedSubRoute3Code(userId);
      final subRoute3Name = await _selectionService.getSelectedSubRoute3(userId);
      
      if (mounted && !_isDisposed) {
        setState(() {
          _selectedRouteCode = mainRouteCode;
          
          // ✅ รวมเส้นทางทั้งหมด
          _allSelectedRouteCodes = [];
          _routeNames = {};
          
          // เพิ่มเส้นทางหลัก
          if (mainRouteCode != null && mainRouteCode.isNotEmpty) {
            _allSelectedRouteCodes.add(mainRouteCode);
            _routeNames[mainRouteCode] = mainRouteName ?? mainRouteCode;
          }
          
          // เพิ่มเส้นทางรอง
          if (subRoute1Code != null && subRoute1Code.isNotEmpty) {
            if (!_allSelectedRouteCodes.contains(subRoute1Code)) {
              _allSelectedRouteCodes.add(subRoute1Code);
              _routeNames[subRoute1Code] = subRoute1Name ?? subRoute1Code;
            }
          }
          
          if (subRoute2Code != null && subRoute2Code.isNotEmpty) {
            if (!_allSelectedRouteCodes.contains(subRoute2Code)) {
              _allSelectedRouteCodes.add(subRoute2Code);
              _routeNames[subRoute2Code] = subRoute2Name ?? subRoute2Code;
            }
          }
          
          if (subRoute3Code != null && subRoute3Code.isNotEmpty) {
            if (!_allSelectedRouteCodes.contains(subRoute3Code)) {
              _allSelectedRouteCodes.add(subRoute3Code);
              _routeNames[subRoute3Code] = subRoute3Name ?? subRoute3Code;
            }
          }
        });
      }
      
      print('🛣️ Main route: $mainRouteName ($mainRouteCode)');
      print('🛣️ All routes (${_allSelectedRouteCodes.length}): ${_allSelectedRouteCodes.join(", ")}');
      print('📋 Route names: $_routeNames');
      
    } catch (e) {
      print('❌ Error loading selected routes: $e');
    }
  }

  // ดึงรายชื่อพนักงานที่ใช้งานจาก Firebase (ยกเว้นตัวเอง)
  Future<List<String>> _getOtherActiveEmployees() async {
    try {
      print('🔍 Getting other active employees from Firebase (excluding self)...');
      final employeeIds = <String>{};
      
      // วิธีที่ 1: สแกนจาก members collection
      try {
        print('📋 Scanning members collection...');
        final membersSnapshot = await FirebaseFirestore.instance
            .collection('members')
            .where('role', isEqualTo: 'user')
            .get()
            .timeout(Duration(seconds: 10));
            
        for (final doc in membersSnapshot.docs) {
          final memberId = doc.id;
          // ✅ ยกเว้นตัวเอง
          if (memberId != widget.member.id && RegExp(r'^\d{4}$').hasMatch(memberId)) {
            employeeIds.add(memberId);
          }
        }
        
        print('✅ Members collection: found ${employeeIds.length} other employees');
        
      } catch (e) {
        print('⚠️ Members collection query failed: $e');
      }
      
      // วิธีที่ 2: สแกนจาก vehicle_selections collection
      if (employeeIds.length < 5) {
        try {
          print('📋 Scanning vehicle_selections...');
          final selectionsSnapshot = await FirebaseFirestore.instance
              .collection('vehicle_selections')
              .get()
              .timeout(Duration(seconds: 5));
          
          for (final doc in selectionsSnapshot.docs) {
            final userId = doc.id;
            // ✅ ยกเว้นตัวเอง
            if (userId != widget.member.id && RegExp(r'^\d{4}$').hasMatch(userId)) {
              employeeIds.add(userId);
            }
          }
          
          print('✅ Vehicle selections: found ${employeeIds.length} total other employees');
          
        } catch (e) {
          print('⚠️ Vehicle selections scan failed: $e');
        }
      }
      
      final result = employeeIds.toList()..sort();
      
      print('✅ Total other active employees found: ${result.length}');
      print('👥 Other employee IDs: ${result.take(10).join(", ")}${result.length > 10 ? "..." : ""}');
      
      if (result.isEmpty) {
        print('⚠️ No other employees found');
      }
      
      return result;
      
    } catch (e) {
      print('❌ Error getting other active employees: $e');
      return [];
    }
  }

  // โหลดข้อมูลลังสินค้าที่ shipped แล้ว (ใช้โครงสร้างใหม่และ cache)
  Future<void> _loadShippedGoods() async {
    if (_selectedRouteCode == null) return;

    try {
      // ใช้ cache validation
      final cacheKey = 'shipped_goods_${widget.member.id}_$_selectedRouteCode';
      await DataCache.getCachedPickups(cacheKey, () async {
        return []; // Return empty since we handle real data separately
      });

      // โหลดข้อมูลจริง
      await _loadRealShippedGoods();
      
    } catch (e) {
      print('❌ Error loading shipped goods: $e');
    }
  }
  
  // โหลดข้อมูล shipped goods จริง (จากพนักงานคนอื่นในเส้นทางที่เลือก)
  Future<void> _loadRealShippedGoods() async {
    if (_allSelectedRouteCodes.isEmpty || _isDisposed) return;

    try {
      final now = DateTime.now();
      final yesterday = now.subtract(Duration(days: 1));
      
      // ✅ สร้าง date keys สำหรับวันนี้และเมื่อวาน (ใช้วันที่สแกนจริง สำหรับ Shipping Collection)
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final yesterdayKey = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      
      print('📅 Querying Shipping Collection for dates:');
      print('   - Today: $todayKey (current shipping date)');
      print('   - Yesterday: $yesterdayKey');
      
      // ✅ ดึงรายชื่อพนักงานคนอื่น (ไม่รวมตัวเอง)
      final otherEmployees = await _getOtherActiveEmployees();
      
      print('📦 Loading shipped goods from ${otherEmployees.length} other employees in ${_allSelectedRouteCodes.length} selected routes...');
      print('👥 Other employees: ${otherEmployees.take(5).join(", ")}${otherEmployees.length > 5 ? "..." : ""}');
      print('🛣️ Routes: ${_allSelectedRouteCodes.join(", ")}');
      
      // ✅ สร้าง futures ทั้งหมดแบบ parallel
      final allFutures = <Future<List<Map<String, dynamic>>>>[];
      
      for (final employeeId in otherEmployees) {
        for (final routeCode in _allSelectedRouteCodes) {
          for (final dateKey in [todayKey, yesterdayKey]) {
            allFutures.add(
              _fetchShippedDataFromEmployee(employeeId, dateKey, 'goods', routeCode)
            );
          }
        }
      }
      
      print('🚀 Executing ${allFutures.length} parallel queries...');
      
      // ✅ Execute in parallel with global timeout
      final allResults = await Future.wait(allFutures).timeout(
        Duration(seconds: 30),
        onTimeout: () {
          print('⏰ Timeout loading shipped goods after 30 seconds');
          return List.generate(allFutures.length, (_) => <Map<String, dynamic>>[]);
        },
      );
      
      // รวมข้อมูลทั้งหมด
      final allShippedData = <Map<String, dynamic>>[];
      for (final result in allResults) {
        allShippedData.addAll(result);
      }
      
      // ✅ จำกัดจำนวนข้อมูลสูงสุด 200 รายการ
      final limitedData = allShippedData.take(200).toList();
      
      if (allShippedData.length > 200) {
        print('⚠️ Data limited: ${allShippedData.length} → 200 items');
      }

      if (mounted && !_isDisposed) {
        setState(() {
          _shippedGoodsData = limitedData;
        });
      }
      
      print('📦 Loaded ${limitedData.length} shipped goods from ${otherEmployees.length} employees × ${_allSelectedRouteCodes.length} routes');
    } catch (e) {
      print('❌ Error loading real shipped goods: $e');
      if (mounted && !_isDisposed) {
        setState(() {
          _shippedGoodsData = [];
        });
      }
    }
  }
  
  // ดึงข้อมูลจากพนักงานคนอื่นในวันและเส้นทางเฉพาะ (เฉพาะสถานะ pending)
  Future<List<Map<String, dynamic>>> _fetchShippedDataFromEmployee(
    String employeeId,
    String dateKey, 
    String dataType,
    String routeCode
  ) async {
    try {
      // ✅ โครงสร้าง Shipping Collection: Logistics/shipping/{employeeId}/{currentDateKey}/{routeCode}
      // dateKey = วันที่สแกนจริง (current date), ไม่ใช่ originalDateKey
      final firestore = FirebaseFirestore.instance;
      final shippingRef = firestore
          .collection('Logistics')
          .doc('shipping')
          .collection(employeeId)  // ✅ ใช้ employeeId ของคนอื่น
          .doc(dateKey)             // ✅ ใช้วันที่สแกนจริง (today/yesterday)
          .collection(routeCode);

      // ✅ ลด timeout จาก 10 เป็น 5 วินาที เพื่อ fail fast
      final snapshot = await shippingRef.get().timeout(
        Duration(seconds: 5),
        onTimeout: () {
          print('⏰ Query timeout: $employeeId/$dateKey/$routeCode/$dataType');
          throw TimeoutException('Query timeout');
        },
      );
      
      final shippedData = <Map<String, dynamic>>[];

      for (final doc in snapshot.docs) {
        if (doc.id.endsWith('_$dataType')) {
          final data = doc.data();
          
          // ✅ กรองเฉพาะสถานะ pending (ยังไม่จัดส่ง)
          final status = data['status']?.toString().toLowerCase() ?? 'pending';
          
          // ✅ แสดงเฉพาะข้อมูลที่:
          // - ไม่มี status (ถือว่าเป็น pending)
          // - status = 'pending'
          // - status = 'in_progress'
          // ไม่แสดง: delivered, completed, transferred
          if (status == 'delivered' || 
              status == 'completed' || 
              status == 'transferred') {
            print('   ⏭️ Skipped $employeeId/${doc.id}: status=$status (already processed)');
            continue; // ข้ามรายการนี้
          }
          
          if (data.isNotEmpty) {
            data['docId'] = doc.id;
            data['customerId'] = doc.id.replaceAll('_$dataType', '');
            data['employeeId'] = employeeId; // ✅ เก็บรหัสพนักงานที่แท้จริง
            data['routeCode'] = routeCode;
            data['routeName'] = _routeNames[routeCode] ?? routeCode;
            data['shippedDate'] = dateKey;
            data['dataType'] = dataType;
            data['isMainRoute'] = routeCode == _selectedRouteCode;
            data['status'] = status; // ✅ เก็บ status เพื่อใช้ต่อ
            // ✅ เก็บรูปลูกค้า (memimg จะมาจาก Firebase document แล้ว)
            // ถ้าไม่มี ให้ใช้ค่าว่าง
            if (!data.containsKey('memimg')) {
              data['memimg'] = '';
            }
            shippedData.add(data);
          }
        }
      }

      if (shippedData.isNotEmpty) {
        print('   ✅ $employeeId/$routeCode/$dataType: ${shippedData.length} items (pending only)');
      }

      return shippedData;
    } catch (e) {
      // ✅ Return empty แทน throw error เพื่อไม่ให้ query อื่น fail
      if (e is! TimeoutException) {
        print('⚠️ Error: $employeeId/$routeCode/$dataType - $e');
      }
      return <Map<String, dynamic>>[];
    }
  }
  
  // โหลดข้อมูลใบวางบิลที่ shipped แล้ว (จากพนักงานคนอื่นในเส้นทางที่เลือก)
  Future<void> _loadShippedInvoices() async {
    if (_allSelectedRouteCodes.isEmpty || _isDisposed) return;

    try {
      final now = DateTime.now();
      final yesterday = now.subtract(Duration(days: 1));
      
      // ✅ สร้าง date keys สำหรับวันนี้และเมื่อวาน (ใช้วันที่สแกนจริง สำหรับ Shipping Collection)
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final yesterdayKey = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      
      print('📅 Querying Shipping Collection for invoices dates:');
      print('   - Today: $todayKey (current shipping date)');
      print('   - Yesterday: $yesterdayKey');
      
      // ✅ ดึงรายชื่อพนักงานคนอื่น (ไม่รวมตัวเอง)
      final otherEmployees = await _getOtherActiveEmployees();
      
      print('📋 Loading shipped invoices from ${otherEmployees.length} other employees in ${_allSelectedRouteCodes.length} selected routes...');
      
      // ✅ สร้าง futures ทั้งหมดแบบ parallel
      final allFutures = <Future<List<Map<String, dynamic>>>>[];
      
      for (final employeeId in otherEmployees) {
        for (final routeCode in _allSelectedRouteCodes) {
          for (final dateKey in [todayKey, yesterdayKey]) {
            allFutures.add(
              _fetchShippedDataFromEmployee(employeeId, dateKey, 'invoices', routeCode)
            );
          }
        }
      }
      
      print('🚀 Executing ${allFutures.length} parallel queries for invoices...');
      
      // ✅ Execute in parallel with global timeout
      final allResults = await Future.wait(allFutures).timeout(
        Duration(seconds: 30),
        onTimeout: () {
          print('⏰ Timeout loading shipped invoices after 30 seconds');
          return List.generate(allFutures.length, (_) => <Map<String, dynamic>>[]);
        },
      );
      
      // รวมข้อมูลทั้งหมด
      final allShippedData = <Map<String, dynamic>>[];
      for (final result in allResults) {
        allShippedData.addAll(result);
      }
      
      // ✅ จำกัดจำนวนข้อมูลสูงสุด 200 รายการ
      final limitedData = allShippedData.take(200).toList();
      
      if (allShippedData.length > 200) {
        print('⚠️ Data limited: ${allShippedData.length} → 200 items');
      }

      if (mounted && !_isDisposed) {
        setState(() {
          _shippedInvoicesData = limitedData;
        });
      }
      
      print('📋 Loaded ${limitedData.length} shipped invoices from ${otherEmployees.length} employees × ${_allSelectedRouteCodes.length} routes');
    } catch (e) {
      print('❌ Error loading shipped invoices: $e');
      if (mounted && !_isDisposed) {
        setState(() {
          _shippedInvoicesData = [];
        });
      }
    }
  }

  // ✅ จัดการข้อมูลจาก hardware scanner (เหมือน shipping_detail_screen.dart)
  void _handleHardwareScannerInput(String character) {
    // รีเซ็ต timer เมื่อมีการรับข้อมูลใหม่
    _scannerTimer?.cancel();
    
    if (character == '\n' || character == '\r') {
      // เมื่อพบ Enter หรือ Return แสดงว่าสแกนเสร็จแล้ว
      if (_scannerBuffer.isNotEmpty) {
        final scannedData = _scannerBuffer.trim();
        print('🔍 Hardware scanner input completed: "$scannedData"');
        
        // แสดงข้อมูลใน TextField ชั่วคราว
        if (mounted && !_isDisposed) {
          setState(() {
            _searchController.text = scannedData;
          });
        }
        
        // ค้นหาข้อมูล
        _searchShippedData(scannedData).then((_) {
          if (mounted && !_isDisposed) {
            setState(() {
              _searchController.clear();
            });
            // Focus กลับไปที่ TextField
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
      _scannerTimer = Timer(const Duration(milliseconds: 500), () {
        if (_scannerBuffer.isNotEmpty) {
          print('⏰ Scanner buffer timeout, clearing: "$_scannerBuffer"');
          _scannerBuffer = '';
        }
      });
    }
  }

  // ค้นหาข้อมูลที่ shipped แล้ว
  Future<void> _searchShippedData(String searchTerm) async {
    if (searchTerm.trim().isEmpty || _isDisposed) return;

    final cleanSearchTerm = searchTerm.trim().toUpperCase();
    print('🔍 Searching shipped data for: $cleanSearchTerm');

    try {
      final allData = [..._shippedGoodsData, ..._shippedInvoicesData];
      int foundCount = 0;
      Map<String, dynamic>? firstMatch;

      for (final data in allData) {
        // ค้นหาในรหัสลูกค้า หรือ shipment numbers
        final customerId = data['customerId']?.toString().toUpperCase() ?? '';
        final scannedShipments = data['scannedShipments'] as List<dynamic>? ?? [];
        
        bool found = customerId.contains(cleanSearchTerm);
        
        if (!found) {
          // ค้นหาใน shipment numbers
          for (final shipment in scannedShipments) {
            if (shipment.toString().toUpperCase().contains(cleanSearchTerm)) {
              found = true;
              
              // ✅ บันทึกการสแกน shipment นี้สำหรับการโอนงาน
              final customerKey = data['customerId']?.toString() ?? '';
              if (customerKey.isNotEmpty) {
                if (!_transferScanProgress.containsKey(customerKey)) {
                  _transferScanProgress[customerKey] = <String>{};
                }
                _transferScanProgress[customerKey]!.add(shipment.toString().trim());
                print('✅ Shipment scanned for transfer: $shipment (Customer: $customerKey)');
              }
              
              break;
            }
          }
        }

        if (found) {
          foundCount++;
          if (firstMatch == null) {
            firstMatch = data;
          }
        }
      }

      if (foundCount == 0) {
        if (mounted && !_isDisposed) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('ไม่พบผลการค้นหา: $cleanSearchTerm'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted && !_isDisposed) {
          // แสดงข้อมูลที่พบ
          final isGoods = firstMatch!['docId']?.toString().endsWith('_goods') == true;
          final customerId = firstMatch['customerId']?.toString() ?? '';
          final scannedCount = _transferScanProgress[customerId]?.length ?? 0;
          final totalCount = (firstMatch['scannedShipments'] as List? ?? []).length;
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('พบ $foundCount รายการ - $customerId (สแกนแล้ว $scannedCount/$totalCount)'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
          
          // เปลี่ยน tab ไปที่ข้อมูลที่พบ และ rebuild UI
          setState(() {
            _selectedTabIndex = isGoods ? 0 : 1;
          });
        }
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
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
                          'โอนงานจัดส่ง',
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
            _buildQRScannerSection(),

            context.heightBox(12),

            // Data Type Tabs
            _buildDataTypeTabs(),

            context.heightBox(12),

            // Content Area
            Expanded(
              child: GlassContainer(
                child: _isLoading
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const CircularProgressIndicator(
                              color: Colors.white,
                            ),
                            const SizedBox(height: 16),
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
                        backgroundColor: Colors.orange.shade700,
                        onRefresh: () async {
                          print('🔄 Pull-to-refresh triggered on Shipped Data tab');
                          await _loadInitialData();
                        },
                        child: _buildTabContent(),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // QR Scanner Section
  Widget _buildQRScannerSection() {
    return GlassContainer(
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
                // ✅ เพิ่ม RawKeyboardListener เหมือน shipping_detail_screen.dart
                child: RawKeyboardListener(
                  focusNode: _searchFocusNode,
                  autofocus: true, // ✅ เปิด auto focus เพื่อรับข้อมูลจาก hardware scanner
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
                    readOnly: true, // ✅ เปลี่ยนเป็น readOnly เหมือน shipping_detail_screen.dart
                    enableInteractiveSelection: false, // ✅ ป้องกันการคัดลอก
                    onChanged: (value) {
                      // Just trigger UI rebuild for suffix icon
                      if (mounted && !_isDisposed) {
                        setState(() {});
                      }
                    },
                    onSubmitted: (value) async {
                      if (value.isNotEmpty) {
                        await _searchShippedData(value);
                        if (mounted && !_isDisposed) {
                          setState(() {
                            _searchController.clear();
                          });
                          // ✅ Focus กลับไปที่ TextField
                          Future.delayed(const Duration(milliseconds: 100), () {
                            if (mounted && !_isDisposed) {
                              _searchFocusNode.requestFocus();
                            }
                          });
                        }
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
                                  await _searchShippedData(_searchController.text);
                                  // ✅ ล้าง TextField และคง focus
                                  if (mounted && !_isDisposed) {
                                    setState(() {
                                      _searchController.clear();
                                    });
                                    Future.delayed(const Duration(milliseconds: 100), () {
                                      if (mounted && !_isDisposed) {
                                        _searchFocusNode.requestFocus();
                                      }
                                    });
                                  }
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
                  onPressed: () async {
                    // ✅ เปิดกล้องสแกน QR Code
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => _QRScannerScreen(
                          onScanSuccess: (scannedData) {
                            // ค้นหาข้อมูลเมื่อสแกนสำเร็จ
                            _searchShippedData(scannedData);
                          },
                        ),
                      ),
                    );
                    
                    if (result != null && mounted && !_isDisposed) {
                      // Focus กลับไปที่ TextField
                      _searchFocusNode.requestFocus();
                    }
                  },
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
    );
  }

  // Data Type Tabs
  Widget _buildDataTypeTabs() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 0),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(
              index: 0,
              title: 'ลังสินค้า',
              icon: Icons.inventory_2,
              count: _shippedGoodsData.length,
              color: Colors.blue,
            ),
          ),
          context.widthBox(8),
          Expanded(
            child: _buildTabButton(
              index: 1,
              title: 'ใบวางบิล',
              icon: Icons.receipt_long,
              count: _shippedInvoicesData.length,
              color: Colors.green,
            ),
          ),
        ],
      ),
    );
  }

  // Build Tab Button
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
        if (mounted && !_isDisposed) {
          setState(() {
            _selectedTabIndex = index;
          });
        }
      },
      child: Container(
        padding: DesignSystem.responsiveSymmetric(context, vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected 
              ? color.withOpacity(0.2)
              : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
          ),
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
              size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
            ),
            context.widthBox(8),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isSelected ? Colors.white : Colors.white.withOpacity(0.7),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                textAlign: TextAlign.center,
              ),
            ),
            if (count > 0)
              Container(
                padding: DesignSystem.responsiveSymmetric(context, horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(
                    DesignSystem.responsiveRadius(context, DesignSystem.radiusSmall),
                  ),
                ),
                child: Text(
                  count.toString(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Tab Content - แสดงข้อมูลตาม tab ที่เลือก
  Widget _buildTabContent() {
    return _selectedTabIndex == 0
        ? _buildShippedGoodsTab()
        : _buildShippedInvoicesTab();
  }

  // Shipped Goods Tab - แท็บลังสินค้าที่ shipped แล้ว (แบบจัดกลุ่มตามเส้นทาง)
  Widget _buildShippedGoodsTab() {
    final dataToShow = _shippedGoodsData;

    if (dataToShow.isEmpty) {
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
                    Icons.inventory_2,
                    size: DesignSystem.responsiveIconSize(context, 80, minSize: 56, maxSize: 120),
                    color: Colors.white.withOpacity(0.7),
                  ),
                  context.heightBox(16),
                  Text(
                    'ไม่มีลังสินค้าที่กำลังจัดส่ง',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(
                          color: Colors.white.withOpacity(0.8),
                        ),
                  ),
                  context.heightBox(8),
                  Text(
                    'ข้อมูลจาก ${_allSelectedRouteCodes.length} เส้นทาง',
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(
                          color: Colors.white.withOpacity(0.6),
                        ),
                    textAlign: TextAlign.center,
                  ),
                  context.heightBox(16),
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

    // จัดกลุ่มข้อมูลตามสถานะการสแกน
    final completeCustomers = <Map<String, dynamic>>[];
    final incompleteCustomers = <Map<String, dynamic>>[];
    
    for (final data in dataToShow) {
      final customerId = data['customerId']?.toString() ?? '';
      final totalShipments = (data['scannedShipments'] as List? ?? []).length;
      final scannedCount = _transferScanProgress[customerId]?.length ?? 0;
      
      if (scannedCount >= totalShipments && totalShipments > 0) {
        completeCustomers.add(data);
      } else {
        incompleteCustomers.add(data);
      }
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.only(
              left: DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
              right: DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
              top: DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
              bottom: completeCustomers.isNotEmpty 
                  ? DesignSystem.responsiveSpacing(context, 100, minSpacing: 80, maxSpacing: 120)
                  : DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // ร้านที่ยังสแกนไม่ครบ
              if (incompleteCustomers.isNotEmpty) ...[
                ..._buildGroupedCustomersByRoute(incompleteCustomers, isComplete: false),
                const SizedBox(height: 16),
              ],
              
              // ร้านที่สแกนครบแล้ว
              if (completeCustomers.isNotEmpty) ...[
                Container(
                  padding: DesignSystem.responsivePadding(context, all: 16),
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
                              '${completeCustomers.length} ร้าน',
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
                          '${completeCustomers.length}',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                context.heightBox(12),
                ..._buildGroupedCustomersByRoute(completeCustomers, isComplete: true),
              ],
              
              // ข้อความแนะนำ Pull-to-Refresh
              context.heightBox(24),
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.refresh,
                      size: 32,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    context.heightBox(8),
                    Text(
                      '⬇️ ลากลงเพื่อรีเฟรชข้อมูล',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              context.heightBox(24),
            ],
          ),
        ),
        
        // Save Button Section (แสดงเมื่อมีร้านที่สแกนครบ)
        if (completeCustomers.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: DesignSystem.responsivePadding(context, all: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.2), width: 1),
              ),
            ),
            child: _buildSaveButton(completeCustomers),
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
      final routeCode = customer['routeCode'] as String? ?? '';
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
      final routeName = firstCustomer['routeName'] as String? ?? routeCode;
      final isMainRoute = firstCustomer['isMainRoute'] as bool? ?? false;

      return Container(
        margin: DesignSystem.responsivePadding(context, bottom: 16),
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
            }),
          ],
        ),
      );
    }).toList();
  }

  // ✅ ฟังก์ชันสร้าง Customer Card (แยกตามร้าน)
  Widget _buildCustomerCard(
    Map<String, dynamic> customerData,
    {required bool isComplete}
  ) {
    final customerId = customerData['customerId']?.toString() ?? 'N/A';
    final employeeId = customerData['employeeId']?.toString() ?? 'N/A';
    final scannedShipments = customerData['scannedShipments'] as List<dynamic>? ?? [];
    final isMainRoute = customerData['isMainRoute'] == true;
    final totalCount = scannedShipments.length;
    final scannedCount = _transferScanProgress[customerId]?.length ?? 0;

    return Container(
      margin: DesignSystem.responsivePadding(context, bottom: 12),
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
                // Customer Image/Icon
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
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                    ),
                    child: (customerData['memimg']?.toString() ?? '').isNotEmpty
                        ? Image.network(
                            customerData['memimg'].toString(),
                            width: DesignSystem.responsiveSpacing(context, 40, minSpacing: 40, maxSpacing: 72),
                            height: DesignSystem.responsiveSpacing(context, 40, minSpacing: 40, maxSpacing: 72),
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
                        'ร้าน $customerId',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'พนักงาน: $employeeId',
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
              children: scannedShipments.map((shipment) {
                final shipmentNo = shipment.toString().trim();
                final isScannedForTransfer = _transferScanProgress[customerId]?.contains(shipmentNo) ?? false;
                
                return Container(
                  margin: DesignSystem.responsivePadding(context, bottom: 8),
                  padding: DesignSystem.responsivePadding(context, all: 12),
                  decoration: BoxDecoration(
                    color: isScannedForTransfer
                        ? Colors.green.withOpacity(0.1)
                        : Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                    ),
                    border: Border.all(
                      color: isScannedForTransfer
                          ? Colors.green.withOpacity(0.3)
                          : Colors.white.withOpacity(0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isScannedForTransfer
                            ? Icons.check_circle
                            : Icons.qr_code_scanner,
                        color: isScannedForTransfer
                            ? Colors.green
                            : Colors.white.withOpacity(0.7),
                        size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                      ),
                      context.widthBox(12),
                      Expanded(
                        child: Text(
                          shipmentNo,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: isScannedForTransfer
                                    ? Colors.green
                                    : Colors.white.withOpacity(0.9),
                                fontWeight: isScannedForTransfer
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                        ),
                      ),
                      if (isScannedForTransfer)
                        Container(
                          padding: DesignSystem.responsiveSymmetric(context, horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(
                              DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                            ),
                          ),
                          child: Text(
                            'สแกนแล้ว',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ✅ ฟังก์ชันสร้างปุ่มบันทึก
  Widget _buildSaveButton(List<Map<String, dynamic>> completeCustomers) {
    return ElevatedButton(
      onPressed: _isTransferring ? null : () async {
        // แสดง confirmation dialog
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('ยืนยันการรับโอนงาน'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('คุณต้องการรับโอนงาน ${completeCustomers.length} ร้านใช่หรือไม่?'),
                context.heightBox(12),
                Container(
                  padding: DesignSystem.responsivePadding(context, all: 12),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(
                      DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                    ),
                    border: Border.all(color: Colors.green.withOpacity(0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ...completeCustomers.take(5).map((data) {
                        final customerId = data['customerId']?.toString() ?? '';
                        final totalShipments = (data['scannedShipments'] as List? ?? []).length;
                        return Padding(
                          padding: DesignSystem.responsivePadding(context, bottom: 4),
                          child: Text('• $customerId ($totalShipments shipments)'),
                        );
                      }),
                      if (completeCustomers.length > 5)
                        Padding(
                          padding: DesignSystem.responsivePadding(context, top: 4),
                          child: Text(
                            '... และอีก ${completeCustomers.length - 5} ร้าน',
                            style: const TextStyle(fontStyle: FontStyle.italic),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('ยกเลิก'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                ),
                child: const Text('ยืนยันรับโอน'),
              ),
            ],
          ),
        );

        if (confirmed == true) {
          // ✅ ดึง GPS Location ก่อนรับโอน
          Map<String, dynamic>? gpsLocation;
          try {
            gpsLocation = await _getCurrentLocation();
            if (gpsLocation != null) {
              print('📍 GPS location captured for batch transfer');
            } else {
              print('⚠️ GPS location not available for batch transfer');
            }
          } catch (e) {
            print('⚠️ GPS error (non-blocking): $e');
            gpsLocation = null;
          }
          
          // ✅ เตรียมข้อมูลสำหรับ API
          final apiCustomersMap = <String, Map<String, dynamic>>{};
          String? transferredFrom;
          String? routeCode;
          
          // รับโอนทีละร้าน และเก็บข้อมูลสำหรับ API
          int successCount = 0;
          int failCount = 0;
          
          for (final customerData in completeCustomers) {
            try {
              await _transferShippedDataToSelf(customerData);
              successCount++;
              
              // ✅ เก็บข้อมูลสำหรับ API
              if (transferredFrom == null) {
                transferredFrom = customerData['employeeId'] as String?;
                routeCode = customerData['routeCode'] as String?;
              }
              
              final customerId = customerData['customerId'] as String?;
              final scannedShipments = customerData['scannedShipments'] as List? ?? [];
              final dataType = customerData['dataType'] as String? ?? 'goods';
              
              if (customerId != null && scannedShipments.isNotEmpty) {
                apiCustomersMap[customerId] = {
                  'memCode': customerId,
                  'invoice': dataType == 'invoices' ? 1 : 0,
                  'shipments': scannedShipments.map((shipment) => {
                    'shipmentNo': shipment.toString(),
                    'status': 'shipped',
                  }).toList(),
                };
              }
              
            } catch (e) {
              print('❌ Failed to transfer ${customerData['customerId']}: $e');
              failCount++;
            }
          }
          
          // ✅ ส่งข้อมูลไปยัง API (ถ้ามีข้อมูล)
          if (apiCustomersMap.isNotEmpty && transferredFrom != null && routeCode != null) {
            print('📡 Sending transfer data to API...');
            print('   - Customers: ${apiCustomersMap.length}');
            print('   - From: $transferredFrom → To: ${widget.member.id}');
            
            try {
              await _sendTransferToAPI(
                transferredBy: widget.member.id,
                transferredFrom: transferredFrom,
                routeCode: routeCode,
                gpsLocation: gpsLocation,
                customers: apiCustomersMap.values.toList(),
              );
              print('✅ API call successful for batch transfer');
            } catch (apiError) {
              print('⚠️ API call failed (non-blocking): $apiError');
              // ไม่บล็อกการทำงาน เพราะข้อมูลหลักบันทึกใน Firebase แล้ว
            }
          } else {
            print('📡 No data to send to API');
          }
          
          if (mounted && !_isDisposed) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('รับโอนสำเร็จ $successCount ร้าน${failCount > 0 ? ', ล้มเหลว $failCount ร้าน' : ''}'),
                backgroundColor: failCount > 0 ? Colors.orange : Colors.green,
                duration: const Duration(seconds: 3),
              ),
            );
            
            // Reload ข้อมูล
            await _loadInitialData();
          }
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.green,
        padding: DesignSystem.responsiveSymmetric(context, vertical: 16, horizontal: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.save, size: DesignSystem.responsiveIconSize(context, 24, minSize: 20, maxSize: 36)),
          context.widthBox(8),
          Text(
            'รับโอนงาน (${completeCustomers.length} ร้าน)',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }

  // Shipped Invoices Tab - แท็บใบวางบิลที่ shipped แล้ว (แบบจัดกลุ่มตามเส้นทาง)
  Widget _buildShippedInvoicesTab() {
    final dataToShow = _shippedInvoicesData;

    if (dataToShow.isEmpty) {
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
                    Icons.receipt_long,
                    size: DesignSystem.responsiveIconSize(context, 80, minSize: 56, maxSize: 120),
                    color: Colors.white.withOpacity(0.7),
                  ),
                  context.heightBox(16),
                  Text(
                    'ไม่มีใบวางบิลที่กำลังจัดส่ง',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(
                          color: Colors.white.withOpacity(0.8),
                        ),
                  ), 
                  context.heightBox(8),
                  Text(
                    'ข้อมูลจาก ${_allSelectedRouteCodes.length} เส้นทาง',
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(
                          color: Colors.white.withOpacity(0.6),
                        ),
                    textAlign: TextAlign.center,
                  ),
                  context.heightBox(16),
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

    // จัดกลุ่มข้อมูลตามสถานะการสแกน
    final completeCustomers = <Map<String, dynamic>>[];
    final incompleteCustomers = <Map<String, dynamic>>[];
    
    for (final data in dataToShow) {
      final customerId = data['customerId']?.toString() ?? '';
      final totalShipments = (data['scannedShipments'] as List? ?? []).length;
      final scannedCount = _transferScanProgress[customerId]?.length ?? 0;
      
      if (scannedCount >= totalShipments && totalShipments > 0) {
        completeCustomers.add(data);
      } else {
        incompleteCustomers.add(data);
      }
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.only(
              left: DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
              right: DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
              top: DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
              bottom: completeCustomers.isNotEmpty 
                  ? DesignSystem.responsiveSpacing(context, 100, minSpacing: 80, maxSpacing: 120)
                  : DesignSystem.responsiveSpacing(context, 16, minSpacing: 12, maxSpacing: 24),
            ),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              // ร้านที่ยังสแกนไม่ครบ
              if (incompleteCustomers.isNotEmpty) ...[
                ..._buildGroupedCustomersByRoute(incompleteCustomers, isComplete: false),
                const SizedBox(height: 16),
              ],
              
              // ร้านที่สแกนครบแล้ว
              if (completeCustomers.isNotEmpty) ...[
                Container(
                  padding: DesignSystem.responsivePadding(context, all: 16),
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
                              '${completeCustomers.length} ร้าน',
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
                          '${completeCustomers.length}',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ..._buildGroupedCustomersByRoute(completeCustomers, isComplete: true),
              ],
              
              // ข้อความแนะนำ Pull-to-Refresh
              context.heightBox(24),
              Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.refresh,
                      size: 32,
                      color: Colors.white.withOpacity(0.3),
                    ),
                    context.heightBox(8),
                    Text(
                      '⬇️ ลากลงเพื่อรีเฟรชข้อมูล',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.4),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              context.heightBox(24),
            ],
          ),
        ),
        
        // Save Button Section (แสดงเมื่อมีร้านที่สแกนครบ)
        if (completeCustomers.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: DesignSystem.responsivePadding(context, all: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              border: Border(
                top: BorderSide(color: Colors.white.withOpacity(0.2), width: 1),
              ),
            ),
            child: _buildSaveButton(completeCustomers),
          ),
        ],
      ],
    );
  }

  // ✅ แสดง Dialog ยืนยันการรับโอนงาน (ฟังก์ชันเดี่ยวไม่ใช้แล้ว - ใช้ใน _buildSaveButton แทน)
  // เก็บไว้สำหรับ backward compatibility
  // ignore: unused_element
  Widget _buildShippedDataCard_DEPRECATED(Map<String, dynamic> data, {required bool isGoods}) {
    final customerId = data['customerId']?.toString() ?? 'N/A';
    final employeeId = data['employeeId']?.toString() ?? 'N/A'; // ✅ รหัสพนักงานที่ shipped
    final scannedShipments = data['scannedShipments'] as List<dynamic>? ?? [];
    final routeCode = data['routeCode']?.toString() ?? '';
    final routeName = data['routeName']?.toString() ?? routeCode;
    final isMainRoute = data['isMainRoute'] == true;
    final shippedDate = data['shippedDate']?.toString() ?? '';
    final timestamp = data['timestamp'];
    
    // แปลง timestamp เป็นเวลาที่อ่านได้
    String shippedTime = 'N/A';
    if (timestamp != null) {
      try {
        final dateTime = (timestamp as Timestamp).toDate();
        shippedTime = '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
      } catch (e) {
        shippedTime = 'N/A';
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Icon(
                    isGoods ? Icons.inventory_2 : Icons.receipt_long,
                    color: Colors.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'รหัสลูกค้า: $customerId',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            // ✅ แสดงรหัสพนักงาน
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.purple.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person,
                                    size: 12,
                                    color: Colors.purple[200],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    employeeId,
                                    style: TextStyle(
                                      color: Colors.purple[200],
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        // แสดงข้อมูลเส้นทาง
                        Row(
                          children: [
                            Icon(
                              isMainRoute ? Icons.star : Icons.route,
                              color: isMainRoute ? Colors.blue : Colors.orange,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              routeName,
                              style: TextStyle(
                                color: isMainRoute ? Colors.blue : Colors.orange,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: (isMainRoute ? Colors.blue : Colors.orange).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isMainRoute ? 'หลัก' : 'รอง',
                                style: TextStyle(
                                  color: isMainRoute ? Colors.blue : Colors.orange,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                    ),
                    child: Text(
                      isGoods ? 'ลังสินค้า' : 'ใบวางบิล',
                      style: const TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Date and Time Info
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    color: Colors.white.withOpacity(0.7),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    shippedDate,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.access_time,
                    color: Colors.white.withOpacity(0.7),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    shippedTime,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              
              if (scannedShipments.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(color: Colors.white24, height: 1),
                const SizedBox(height: 12),
                
                // Shipment List Header
                Row(
                  children: [
                    Icon(
                      Icons.inventory_2,
                      color: Colors.white.withOpacity(0.7),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'รายการ Shipment (${scannedShipments.length})',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                
                // Shipment Items (แบบเดียวกับหน้า pickup)
                ...scannedShipments.map((shipment) {
                  final shipmentNo = shipment.toString().trim();
                  final isScannedForTransfer = _transferScanProgress[customerId]?.contains(shipmentNo) ?? false;
                  
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isScannedForTransfer
                          ? Colors.green.withOpacity(0.1)
                          : Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isScannedForTransfer
                            ? Colors.green.withOpacity(0.3)
                            : Colors.white.withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isScannedForTransfer
                              ? Icons.check_circle
                              : Icons.qr_code_scanner,
                          color: isScannedForTransfer
                              ? Colors.green
                              : Colors.white.withOpacity(0.7),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            shipmentNo,
                            style: TextStyle(
                              color: isScannedForTransfer
                                  ? Colors.green
                                  : Colors.white.withOpacity(0.9),
                              fontSize: 14,
                              fontWeight: isScannedForTransfer
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                        if (isScannedForTransfer)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'สแกนแล้ว',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ],
              
              // ✅ Action Buttons
              const SizedBox(height: 12),
              const Divider(color: Colors.white24, height: 1),
              const SizedBox(height: 12),
              
              // ✅ แสดงสถานะการสแกน
              Builder(
                builder: (context) {
                  final totalShipments = scannedShipments.length;
                  final scannedCount = _transferScanProgress[customerId]?.length ?? 0;
                  final isFullyScanned = scannedCount >= totalShipments && totalShipments > 0;
                  
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // แสดงความคืบหน้าการสแกน
                      if (totalShipments > 0) ...[
                        Row(
                          children: [
                            Icon(
                              isFullyScanned ? Icons.check_circle : Icons.qr_code_scanner,
                              color: isFullyScanned ? Colors.green : Colors.orange,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isFullyScanned 
                                  ? '✅ สแกนครบแล้ว ($scannedCount/$totalShipments)'
                                  : '📦 กำลังสแกน ($scannedCount/$totalShipments)',
                              style: TextStyle(
                                color: isFullyScanned ? Colors.green : Colors.orange,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // แสดง progress bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: totalShipments > 0 ? scannedCount / totalShipments : 0,
                            backgroundColor: Colors.white.withOpacity(0.2),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              isFullyScanned ? Colors.green : Colors.orange,
                            ),
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      
                      // ปุ่มต่างๆ
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // ปุ่มดูรายละเอียด
                          OutlinedButton.icon(
                            onPressed: () => _showShippedDataDetails(data),
                            icon: const Icon(Icons.info_outline, size: 16),
                            label: const Text('รายละเอียด'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.blue,
                              side: BorderSide(color: Colors.blue.withOpacity(0.5)),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                          ),
                          
                          const SizedBox(width: 8),
                          
                          // ปุ่มรับโอนงาน (เปิดใช้งานเมื่อสแกนครบเท่านั้น)
                          ElevatedButton.icon(
                            onPressed: isFullyScanned 
                                ? () => _confirmTransferToSelf(data)
                                : null,  // ปิดการใช้งานถ้ายังสแกนไม่ครบ
                            icon: Icon(
                              isFullyScanned ? Icons.move_to_inbox : Icons.lock,
                              size: 16,
                            ),
                            label: Text(isFullyScanned ? 'รับโอนงาน' : 'สแกนให้ครบก่อน'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isFullyScanned 
                                  ? Colors.green.withOpacity(0.8)
                                  : Colors.grey.withOpacity(0.5),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ แสดง Dialog ยืนยันการรับโอนงาน
  Future<void> _confirmTransferToSelf(Map<String, dynamic> data) async {
    // ✅ 1. ตรวจสอบสถานะก่อนแสดง dialog
    final status = data['status']?.toString().toLowerCase() ?? '';
    
    // ✅ 2. ป้องกันการโอนงานที่จัดส่งแล้ว
    if (status == 'delivered' || status == 'completed') {
      if (mounted && !_isDisposed) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.block, color: Colors.red),
                const SizedBox(width: 8),
                const Text('ไม่สามารถโอนงานได้'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow('รหัสลูกค้า', data['customerId']),
                _buildDetailRow('พนักงาน', data['employeeId']),
                _buildDetailRow('สถานะ', _getStatusText(status)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ร้านนี้ได้ทำการจัดส่งเรียบร้อยแล้ว\nไม่สามารถโอนงานได้',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('ปิด'),
              ),
            ],
          ),
        );
      }
      return;
    }
    
    // ✅ 3. ป้องกันการโอนงานที่ถูกโอนไปแล้ว
    if (status == 'transferred') {
      if (mounted && !_isDisposed) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.swap_horiz, color: Colors.orange),
                const SizedBox(width: 8),
                const Text('งานถูกโอนไปแล้ว'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow('รหัสลูกค้า', data['customerId']),
                _buildDetailRow('พนักงานเดิม', data['employeeId']),
                if (data['transferredTo'] != null)
                  _buildDetailRow('โอนไปยัง', data['transferredTo']),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.orange, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'งานนี้ถูกโอนไปยังพนักงานคนอื่นแล้ว',
                          style: TextStyle(
                            color: Colors.orange.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('ปิด'),
              ),
            ],
          ),
        );
      }
      return;
    }

    // ✅ 4. ถ้าสถานะปกติ แสดง dialog ยืนยัน
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ยืนยันการรับโอนงาน'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('รหัสลูกค้า', data['customerId']),
            _buildDetailRow('พนักงานเดิม', data['employeeId']),
            _buildDetailRow('เส้นทาง', data['routeName']),
            _buildDetailRow('จำนวน', '${(data['scannedShipments'] as List? ?? []).length} รายการ'),
            _buildDetailRow('สถานะ', _getStatusText(status)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: Colors.green, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'คุณต้องการรับโอนงานนี้ใช่หรือไม่?',
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('ยืนยันรับโอน'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _transferShippedDataToSelf(data);
    }
  }

  // ✅ ส่งข้อมูลไปยัง API
  Future<void> _sendTransferToAPI({
    required String transferredBy,
    required String transferredFrom,
    required String routeCode,
    required Map<String, dynamic>? gpsLocation,
    required List<Map<String, dynamic>> customers,
  }) async {
    print('🌐 ═══════════════════════════════════════════════════');
    print('🌐 _sendTransferToAPI() called');
    print('🌐 Parameters:');
    print('   - transferredBy: $transferredBy');
    print('   - transferredFrom: $transferredFrom');
    print('   - routeCode: $routeCode');
    print('   - gpsLocation: ${gpsLocation != null ? "available" : "null"}');
    print('   - customers count: ${customers.length}');
    print('🌐 ═══════════════════════════════════════════════════');
    
    if (customers.isEmpty) {
      print('⚠️ No customers to send to API - aborting');
      return;
    }

    try {
      final apiUrl = 'https://www.wangpharma.com/API/1061/put-transfer.php';
      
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
        'transferredBy': transferredBy,
        'transferredFrom': transferredFrom,
        'routeCode': routeCode,
        'location': {
          'latitude': gpsLocation?['latitude'] ?? 0.0,
          'longitude': gpsLocation?['longitude'] ?? 0.0,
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
      print('🌐 _sendTransferToAPI() completed');
    }
  }

  // ✅ ฟังก์ชันดึงข้อมูล GPS Location
  Future<Map<String, dynamic>?> _getCurrentLocation() async {
    try {
      print('📍 Getting GPS location...');
      
      // ตรวจสอบว่าเปิด Location Services หรือยัง
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        print('⚠️ Location services are disabled');
        return null;
      }

      // ตรวจสอบ permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          print('⚠️ Location permission denied');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        print('⚠️ Location permission denied forever');
        return null;
      }

      // ดึงตำแหน่งปัจจุบัน
      Position position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 0,
          timeLimit: Duration(seconds: 10),
        ),
      ).timeout(
        Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException('GPS timeout after 10 seconds');
        },
      );

      final locationData = {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'altitude': position.altitude,
        'speed': position.speed,
        'timestamp': position.timestamp.toIso8601String(),
      };

      print('✅ GPS location obtained: ${position.latitude}, ${position.longitude} (accuracy: ${position.accuracy}m)');
      return locationData;
      
    } on TimeoutException catch (e) {
      print('⏰ GPS timeout: $e');
      return null;
    } catch (e) {
      print('❌ Error getting GPS location: $e');
      return null;
    }
  }

  // ✅ ฟังก์ชันโอนงานจริง (พร้อมระบบป้องกันอาการค้าง + GPS)
  Future<void> _transferShippedDataToSelf(Map<String, dynamic> data) async {
    if (_isDisposed) return;
    
    // ✅ 1. Double-tap Protection - ป้องกันการกดซ้ำ
    if (_isTransferring) {
      print('⚠️ Transfer already in progress');
      if (mounted && !_isDisposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ กำลังโอนงานอยู่ กรุณารอสักครู่'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }
    
    setState(() {
      _isTransferring = true;
    });
    
    Timer? dialogTimeout;
    
    try {
      // ✅ 2. แสดง loading dialog พร้อม timeout และป้องกัน back button
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => WillPopScope(
          onWillPop: () async => false, // ป้องกันกด back
          child: const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.white),
                SizedBox(height: 16),
                Text(
                  'กำลังโอนงาน...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      
      // ✅ 2.5. ดึงข้อมูล GPS Location (ไม่บล็อกการทำงาน ถ้า GPS ไม่ได้)
      Map<String, dynamic>? gpsLocation;
      try {
        gpsLocation = await _getCurrentLocation();
        if (gpsLocation != null) {
          print('📍 GPS location captured for transfer');
        } else {
          print('⚠️ GPS location not available, continuing without it');
        }
      } catch (e) {
        print('⚠️ GPS error (non-blocking): $e');
        gpsLocation = null;
      }
      
      // ✅ 3. ตั้ง timeout สำหรับ dialog (60 วินาที)
      dialogTimeout = Timer(const Duration(seconds: 60), () {
        if (mounted && !_isDisposed) {
          try {
            Navigator.of(context, rootNavigator: true).pop(); // ปิด loading dialog
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('⏰ หมดเวลา กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ต'),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 5),
              ),
            );
          } catch (e) {
            print('⚠️ Error closing dialog on timeout: $e');
          }
        }
      });

      final firestore = FirebaseFirestore.instance;
      
      final oldEmployeeId = data['employeeId'] as String;
      final newEmployeeId = widget.member.id;  // ตัวเอง
      final dateKey = data['shippedDate'] as String;
      final routeCode = data['routeCode'] as String;
      final docId = data['docId'] as String;
      
      print('🔄 Starting transfer: $oldEmployeeId → $newEmployeeId');
      print('   Customer: ${data['customerId']}, Route: $routeCode');
      
      // ✅ 4. อ่านข้อมูลล่าสุดจาก Firebase เพื่อตรวจสอบสถานะ
      final oldDocRef = firestore
          .collection('Logistics')
          .doc('shipping')
          .collection(oldEmployeeId)
          .doc(dateKey)
          .collection(routeCode)
          .doc(docId);
      
      final currentDoc = await oldDocRef.get().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException('Failed to read current status');
        },
      );
      
      // ✅ 5. ตรวจสอบว่าเอกสารยังมีอยู่หรือไม่
      if (!currentDoc.exists) {
        throw Exception('ไม่พบข้อมูลงาน อาจถูกลบหรือโอนไปแล้ว');
      }
      
      final currentData = currentDoc.data()!;
      final currentStatus = currentData['status']?.toString().toLowerCase() ?? '';
      
      print('📋 Current status: $currentStatus');
      
      // ✅ 6. ตรวจสอบสถานะอีกครั้ง
      if (currentStatus == 'delivered' || currentStatus == 'completed') {
        throw Exception('ร้านนี้ได้ทำการจัดส่งเรียบร้อยแล้ว ไม่สามารถโอนงานได้');
      }
      
      if (currentStatus == 'transferred') {
        final transferredTo = currentData['transferredTo']?.toString() ?? 'ไม่ทราบ';
        throw Exception('งานนี้ถูกโอนไปยังพนักงาน $transferredTo แล้ว');
      }
      
      // ✅ 7. ดำเนินการโอนงาน
      final batch = firestore.batch();
      
      // Path ใหม่ (ตัวเอง)
      final newDocRef = firestore
          .collection('Logistics')
          .doc('shipping')
          .collection(newEmployeeId)
          .doc(dateKey)
          .collection(routeCode)
          .doc(docId);
      
      // Copy ข้อมูล + เพิ่มข้อมูลการโอน
      final transferData = Map<String, dynamic>.from(currentData);
      
      // ✅ เปลี่ยน employeeId และ userId เป็นของผู้รับโอน
      transferData['employeeId'] = newEmployeeId; // ✅ เปลี่ยนเป็นของผู้รับโอนงาน
      transferData['userId'] = newEmployeeId;     // ✅ เพิ่ม: เปลี่ยน userId ด้วย
      
      // ✅ เก็บข้อมูลเดิมไว้สำหรับตรวจสอบ
      transferData['originalEmployeeId'] = oldEmployeeId; // เก็บ employeeId เดิม
      transferData['originalUserId'] = currentData['userId'] ?? oldEmployeeId; // ✅ เก็บ userId เดิม
      transferData['transferredFrom'] = oldEmployeeId;
      transferData['transferredAt'] = FieldValue.serverTimestamp();
      transferData['transferredBy'] = newEmployeeId;
      transferData['originalTimestamp'] = currentData['timestamp'];
      transferData['status'] = 'shipping';
      
      // ✅ เพิ่มข้อมูล GPS Location
      if (gpsLocation != null) {
        transferData['transferGpsLocation'] = gpsLocation;
        print('✅ GPS location added to transfer data');
      }
      
      transferData.remove('transferredTo'); // ✅ ลบ field ที่ไม่ต้องการ
      
      print('✅ Updated employeeId: $oldEmployeeId → $newEmployeeId');
      print('✅ Updated userId: ${currentData['userId'] ?? oldEmployeeId} → $newEmployeeId');
      
      // เขียนข้อมูลใหม่
      batch.set(newDocRef, transferData);
      
      // อัปเดตข้อมูลเดิม (ไม่ลบ เพื่อเก็บประวัติ) - ไม่บันทึก GPS
      batch.update(oldDocRef, {
        'status': 'transferred',
        'transferredTo': newEmployeeId,
        'transferredAt': FieldValue.serverTimestamp(),
      });
      
      // บันทึก log
      final logRef = firestore
          .collection('Logistics')
          .doc('transfer_logs')
          .collection('transfers')
          .doc();
      
      final logData = {
        'fromEmployee': oldEmployeeId,
        'toEmployee': newEmployeeId,
        'customerId': data['customerId'],
        'routeCode': routeCode,
        'docId': docId,
        'timestamp': FieldValue.serverTimestamp(),
        'type': data['dataType'],
        'itemCount': (currentData['scannedShipments'] as List? ?? []).length,
        'previousStatus': currentStatus,
        'employeeIdChanged': true, // ✅ บันทึกว่ามีการเปลี่ยน employeeId
        'userIdChanged': true,     // ✅ เพิ่ม: บันทึกว่ามีการเปลี่ยน userId
        'previousUserId': currentData['userId'] ?? oldEmployeeId, // ✅ เก็บ userId เดิม
      };
      
      // ✅ เพิ่มข้อมูล GPS Location ใน transfer log
      if (gpsLocation != null) {
        logData['gpsLocation'] = gpsLocation;
        logData['hasGpsLocation'] = true;
        print('✅ GPS location added to transfer log');
      } else {
        logData['hasGpsLocation'] = false;
        print('⚠️ No GPS location available for transfer log');
      }
      
      batch.set(logRef, logData);
      
      // ✅ 8. Commit batch พร้อม timeout
      await batch.commit().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw TimeoutException('Batch commit timeout after 15 seconds');
        },
      );
      
      print('✅ Transfer successful with employeeId updated');
      
    
      // ปิด loading dialog
      if (mounted && !_isDisposed) {
        try {
          Navigator.of(context, rootNavigator: true).pop();
        } catch (e) {
          print('⚠️ Error closing dialog: $e');
        }
      }
      
      // ✅ 9. Clear cache หลังโอนสำเร็จ
      final now = DateTime.now();
      final currentDateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final cacheKey = 'shipping_${newEmployeeId}_$currentDateKey';
      
      print('🗑️ Clearing shipping cache after transfer: $cacheKey');
      DataCache.invalidateCache(cacheKey);
      DataCache.clearAllCache(); // ✅ Clear all cache เพื่อให้แน่ใจ
      
      // แสดงผลสำเร็จ
      if (mounted && !_isDisposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('✅ รับโอนงานลูกค้า ${data['customerId']} สำเร็จ'),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
        
        // Reload ข้อมูล
        await _loadInitialData();
      }
      
    } on TimeoutException catch (e) {
      print('⏰ Transfer timeout: $e');
      
      dialogTimeout?.cancel();
      
      if (mounted && !_isDisposed) {
        try {
          Navigator.of(context, rootNavigator: true).pop();
        } catch (e) {
          print('⚠️ Error closing dialog on timeout: $e');
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.timer_off, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text('⏰ หมดเวลา กรุณาลองใหม่อีกครั้ง'),
                ),
              ],
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 4),
          ),
        );
      }
      
    } catch (e) {
      print('❌ Error transferring data: $e');
      
      dialogTimeout?.cancel();
      
      if (mounted && !_isDisposed) {
        try {
          Navigator.of(context, rootNavigator: true).pop();
        } catch (e) {
          print('⚠️ Error closing dialog on error: $e');
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('❌ ${e.toString()}'),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      
    } finally {
      // ✅ 9. Finally block - รับประกันว่า flag จะถูก reset เสมอ
      dialogTimeout?.cancel();
      
      if (mounted && !_isDisposed) {
        setState(() {
          _isTransferring = false;
        });
      }
      
      print('🔄 Transfer process completed (flag reset)');
    }
  }

  // ✅ แสดงรายละเอียดข้อมูล
  void _showShippedDataDetails(Map<String, dynamic> data) {
    final scannedShipments = data['scannedShipments'] as List? ?? [];
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('รายละเอียดการจัดส่ง'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDetailRow('รหัสลูกค้า', data['customerId']),
              _buildDetailRow('พนักงาน', data['employeeId']),
              _buildDetailRow('เส้นทาง', data['routeName']),
              _buildDetailRow('วันที่', data['shippedDate']),
              _buildDetailRow('ประเภท', data['dataType'] == 'goods' ? 'ลังสินค้า' : 'ใบวางบิล'),
              const Divider(),
              const Text(
                'รายการที่สแกน:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (scannedShipments.isEmpty)
                const Text('- ไม่มีรายการ -', style: TextStyle(fontStyle: FontStyle.italic))
              else
                ...scannedShipments.map((item) => 
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $item'),
                  )
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  // ✅ ฟังก์ชันแปลงสถานะเป็นข้อความภาษาไทย
  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'delivered':
        return '✅ จัดส่งแล้ว';
      case 'completed':
        return '✅ เสร็จสิ้น';
      case 'transferred':
        return '🔄 โอนงานแล้ว';
      case 'pending':
        return '⏳ รอดำเนินการ';
      case 'in_progress':
        return '🚚 กำลังจัดส่ง';
      default:
        return status.isEmpty ? '📦 พร้อมโอน' : status;
    }
  }

  // ✅ Widget สำหรับแสดงรายละเอียดแต่ละบรรทัด
  Widget _buildDetailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text('$value'),
          ),
        ],
      ),
    );
  }
}

// ✅ QR Scanner Screen สำหรับสแกนด้วยกล้อง
class _QRScannerScreen extends StatefulWidget {
  final Function(String) onScanSuccess;

  const _QRScannerScreen({required this.onScanSuccess});

  @override
  State<_QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<_QRScannerScreen> {
  MobileScannerController cameraController = MobileScannerController();
  bool _isProcessing = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final barcode = barcodes.first;
    final String? code = barcode.rawValue;

    if (code != null && code.isNotEmpty) {
      setState(() {
        _isProcessing = true;
      });

      // เล่นเสียง feedback
      HapticFeedback.mediumImpact();

      // ส่งข้อมูลกลับและปิดหน้าจอ
      widget.onScanSuccess(code);
      Navigator.pop(context, code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('สแกน QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(
              cameraController.torchEnabled ? Icons.flash_on : Icons.flash_off,
              color: Colors.white,
            ),
            onPressed: () {
              cameraController.toggleTorch();
              setState(() {});
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // กล้องสแกน
          MobileScanner(
            controller: cameraController,
            onDetect: _onDetect,
          ),

          // Overlay พร้อมกรอบสแกน
          CustomPaint(
            painter: _ScannerOverlayPainter(),
            child: Container(),
          ),

          // คำแนะนำ
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'วาง QR Code ให้อยู่ในกรอบ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isProcessing)
                    const CircularProgressIndicator(
                      color: Colors.white,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ✅ Painter สำหรับวาดกรอบสแกน
class _ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double scanAreaSize = size.width * 0.7;
    final double left = (size.width - scanAreaSize) / 2;
    final double top = (size.height - scanAreaSize) / 2;

    // วาดพื้นหลังสีดำโปร่งแสง
    final backgroundPaint = Paint()
      ..color = Colors.black.withOpacity(0.5);

    canvas.drawPath(
      Path()
        ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
        ..addRect(Rect.fromLTWH(left, top, scanAreaSize, scanAreaSize))
        ..fillType = PathFillType.evenOdd,
      backgroundPaint,
    );

    // วาดกรอบสี่เหลี่ยม
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    canvas.drawRect(
      Rect.fromLTWH(left, top, scanAreaSize, scanAreaSize),
      borderPaint,
    );

    // วาดมุมกรอบ
    final cornerPaint = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;

    const cornerLength = 30.0;

    // มุมซ้ายบน
    canvas.drawLine(
      Offset(left, top),
      Offset(left + cornerLength, top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left, top),
      Offset(left, top + cornerLength),
      cornerPaint,
    );

    // มุมขวาบน
    canvas.drawLine(
      Offset(left + scanAreaSize, top),
      Offset(left + scanAreaSize - cornerLength, top),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left + scanAreaSize, top),
      Offset(left + scanAreaSize, top + cornerLength),
      cornerPaint,
    );

    // มุมซ้ายล่าง
    canvas.drawLine(
      Offset(left, top + scanAreaSize),
      Offset(left + cornerLength, top + scanAreaSize),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left, top + scanAreaSize),
      Offset(left, top + scanAreaSize - cornerLength),
      cornerPaint,
    );

    // มุมขวาล่าง
    canvas.drawLine(
      Offset(left + scanAreaSize, top + scanAreaSize),
      Offset(left + scanAreaSize - cornerLength, top + scanAreaSize),
      cornerPaint,
    );
    canvas.drawLine(
      Offset(left + scanAreaSize, top + scanAreaSize),
      Offset(left + scanAreaSize, top + scanAreaSize - cornerLength),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}