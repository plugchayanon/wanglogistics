import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/member.dart';
import '../../models/vehicle.dart';
import '../../models/vehicle_schedule.dart';
import '../../services/vehicle_schedule_service.dart';
import '../../services/vehicle_service.dart';
import '../../services/vehicle_selection_service.dart';
import '../../widgets/vehicle_schedule/vehicle_schedule_widgets.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../widgets/common/app_drawer.dart';
import '../../widgets/common/schedule_export_dialog.dart';

class VehicleScheduleScreen extends StatefulWidget {
  final Member member;

  const VehicleScheduleScreen({super.key, required this.member});

  @override
  State<VehicleScheduleScreen> createState() => _VehicleScheduleScreenState();
}

class _VehicleScheduleScreenState extends State<VehicleScheduleScreen> {
  final VehicleScheduleService _scheduleService = VehicleScheduleService();
  final VehicleService _vehicleService = VehicleService();
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  final _formKey = GlobalKey<FormState>();
  final _mileageController = TextEditingController();

  bool _isLoading = false;
  Vehicle? _selectedVehicle;
  String? _selectedRoute;
  Map<String, VehicleSchedule?> _todaySchedule = {
    'startWork': null,
    'endWork': null,
  };
  
  // ตัวแปรใหม่สำหรับตัวเลือกพิเศษ
  String? _accommodationOption;
  String? _photoOption;
  Uint8List? _signatureData;
  bool _isSavingData = false;
  
  // ตัวแปรเก็บข้อมูลการทำงานชั่วคราว
  Map<String, dynamic>? _pendingStartWorkData;
  Map<String, dynamic>? _pendingEndWorkData;
  
  // ตัวแปรเก็บข้อมูลที่เก่ากว่าจะถูกบันทึกไป Firebase
  String? _currentWorkSessionKey; // key ของ session ปัจจุบัน
  
  // ตัวแปรสำหรับตรวจสอบว่าข้อมูล pending โหลดเสร็จแล้ว
  bool _isPendingDataLoaded = false;

  @override
  void initState() {
    super.initState();
    // เพิ่ม listener สำหรับ mileage controller เพื่ออัปเดต UI เมื่อมีการกรอกข้อมูล
    _mileageController.addListener(() {
      setState(() {
        // อัปเดต UI เมื่อมีการเปลี่ยนแปลงใน mileage field
      });
    });

    // ตรวจสอบ role ก่อนโหลดข้อมูล
    if (_canAccessSchedule()) {
      _loadInitialData();
    }
  }

  @override
  void dispose() {
    _mileageController.dispose();
    super.dispose();
  }

  // สร้าง key เฉพาะสำหรับ session ปัจจุบัน
  String _generateWorkSessionKey() {
    if (_selectedVehicle == null) {
      throw Exception('No vehicle selected');
    }
    final vehicleLicense = _selectedVehicle!.licenseNumber.replaceAll(' ', '').replaceAll('-', '');
    final memberId = widget.member.id;
    final today = DateTime.now();
    final dateKey = '${today.year}${today.month.toString().padLeft(2, '0')}${today.day.toString().padLeft(2, '0')}';
    return 'work_session_${memberId}_${vehicleLicense}_$dateKey';
  }

  // บันทึกข้อมูล pending ลง SharedPreferences (เชื่อมโยงกับทะเบียนรถ)
  Future<void> _savePendingDataToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // สร้าง key สำหรับ session ปัจจุบัน
      if (_currentWorkSessionKey == null && _selectedVehicle != null) {
        _currentWorkSessionKey = _generateWorkSessionKey();
        print('สร้าง session key ใหม่: $_currentWorkSessionKey');
      } else if (_currentWorkSessionKey != null) {
        print('ใช้ session key เดิม: $_currentWorkSessionKey');
      }
      
      if (_currentWorkSessionKey == null) {
        print('⚠️ Cannot save: No work session key available');
        print('  _selectedVehicle: ${_selectedVehicle?.licenseNumber}');
        print('  widget.member.id: ${widget.member.id}');
        return;
      }

      print('💾 Saving data with session key: $_currentWorkSessionKey');
      
      // บันทึกข้อมูลเริ่มงาน
      if (_pendingStartWorkData != null) {
        Map<String, dynamic> dataToSave = Map.from(_pendingStartWorkData!);
        dataToSave = _prepareDataForStorage(dataToSave);
        final jsonData = jsonEncode(dataToSave);
        final key = '${_currentWorkSessionKey}_start';
        await prefs.setString(key, jsonData);
        print('✅ Saved start work data:');
        print('  Key: $key');
        print('  Data size: ${jsonData.length} characters');
        
        // ตรวจสอบทันที
        final verification = prefs.getString(key);
        print('  Verification: ${verification != null ? '✅ สำเร็จ' : '❌ ล้มเหลว'}');
      }
      
      // บันทึกข้อมูลส่งงาน
      if (_pendingEndWorkData != null) {
        Map<String, dynamic> dataToSave = Map.from(_pendingEndWorkData!);
        dataToSave = _prepareDataForStorage(dataToSave);
        await prefs.setString('${_currentWorkSessionKey}_end', jsonEncode(dataToSave));
        print('Saved end work data for session: $_currentWorkSessionKey');
      }
      
      // บันทึก metadata ของ session
      final sessionMetadata = {
        'vehicleLicense': _selectedVehicle?.licenseNumber,
        'vehicleId': _selectedVehicle?.id,
        'memberId': widget.member.id,
        'route': _selectedRoute,
        'createdAt': DateTime.now().toIso8601String(),
        'lastUpdated': DateTime.now().toIso8601String(),
      };
      await prefs.setString('${_currentWorkSessionKey}_meta', jsonEncode(sessionMetadata));
      
    } catch (e) {
      print('Error saving pending data to storage: $e');
    }
  }

  // เตรียมข้อมูลสำหรับการบันทึกลง SharedPreferences
  Map<String, dynamic> _prepareDataForStorage(Map<String, dynamic> data) {
    Map<String, dynamic> prepared = Map.from(data);
    
    // Debug: ตรวจสอบข้อมูลเข้า
    print('🔧 _prepareDataForStorage - Input data keys: ${data.keys.toList()}');
    print('🔧 type field type: ${data['type']?.runtimeType}');
    print('🔧 type field value: ${data['type']}');
    
    // แปลง Position object เป็น Map
    if (prepared['position'] is Position) {
      Position pos = prepared['position'];
      prepared['position'] = {
        'latitude': pos.latitude,
        'longitude': pos.longitude,
        'accuracy': pos.accuracy,
        'timestamp': pos.timestamp.toIso8601String(),
      };
      print('🔧 Converted Position to Map');
    }
    
    // แปลง DateTime เป็น string
    if (prepared['timestamp'] is DateTime) {
      prepared['timestamp'] = (prepared['timestamp'] as DateTime).toIso8601String();
      print('🔧 Converted DateTime to string');
    }
    
    // แปลง VehicleScheduleType enum เป็น string
    if (prepared['type'] is VehicleScheduleType) {
      prepared['type'] = (prepared['type'] as VehicleScheduleType).toString();
      print('🔧 Converted VehicleScheduleType to string: ${prepared['type']}');
    }
    
    // แปลง member object เป็น Map
    if (prepared['member'] != null && prepared['member'] is! Map) {
      prepared['member'] = {'id': widget.member.id, 'role': widget.member.role.toString()};
    }
    
    // แปลง vehicle object เป็น Map
    if (prepared['vehicle'] != null && prepared['vehicle'] is! Map) {
      prepared['vehicle'] = {
        'id': _selectedVehicle?.id,
        'licenseNumber': _selectedVehicle?.licenseNumber,
        'vehicleType': _selectedVehicle?.vehicleType,
      };
    }
    
    // เก็บข้อมูลสำคัญ
    if (!prepared.containsKey('member')) {
      prepared['member'] = {'id': widget.member.id, 'role': widget.member.role.toString()};
    }
    if (!prepared.containsKey('vehicle')) {
      prepared['vehicle'] = {
        'id': _selectedVehicle?.id,
        'licenseNumber': _selectedVehicle?.licenseNumber,
        'vehicleType': _selectedVehicle?.vehicleType,
      };
    }
    prepared['route'] = _selectedRoute;
    prepared['savedAt'] = DateTime.now().toIso8601String();
    
    return prepared;
  }

  // แปลงข้อมูลกลับจาก SharedPreferences เป็น object ที่ใช้งานได้
  Map<String, dynamic> _restoreDataFromStorage(Map<String, dynamic> data) {
    Map<String, dynamic> restored = Map.from(data);
    
    // แปลง position กลับเป็น Position object
    if (restored['position'] != null && restored['position'] is Map) {
      final posData = restored['position'] as Map<String, dynamic>;
      restored['position'] = Position(
        latitude: posData['latitude']?.toDouble() ?? 0.0,
        longitude: posData['longitude']?.toDouble() ?? 0.0,
        timestamp: posData['timestamp'] != null 
            ? DateTime.parse(posData['timestamp']) 
            : DateTime.now(),
        accuracy: posData['accuracy']?.toDouble() ?? 0.0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
    }
    
    // แปลง timestamp กลับเป็น DateTime
    if (restored['timestamp'] is String) {
      restored['timestamp'] = DateTime.parse(restored['timestamp']);
    }
    
    // แปลง type string กลับเป็น VehicleScheduleType enum
    if (restored['type'] is String) {
      final typeString = restored['type'] as String;
      restored['type'] = VehicleScheduleType.values.firstWhere(
        (e) => e.toString() == typeString,
        orElse: () => VehicleScheduleType.startWork,
      );
    }
    
    // แปลง member และ vehicle กลับเป็น object
    restored['member'] = widget.member;
    restored['vehicle'] = _selectedVehicle;
    
    return restored;
  }

  // โหลดข้อมูล pending จาก SharedPreferences
  Future<void> _loadPendingDataFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // สร้าง key สำหรับ session ปัจจุบัน
      if (_selectedVehicle != null) {
        _currentWorkSessionKey = _generateWorkSessionKey();
        print('🔍 Loading data with session key: $_currentWorkSessionKey');
        
        // ตรวจสอบว่ามีข้อมูลอะไรใน SharedPreferences บ้าง
        final allKeys = prefs.getKeys();
        final sessionKeys = allKeys.where((key) => key.startsWith('work_session_')).toList();
        print('📋 All session keys found: ${sessionKeys.length}');
        for (final key in sessionKeys) {
          print('  - $key');
        }
        
        // โหลด metadata ของ session
        final metaData = prefs.getString('${_currentWorkSessionKey}_meta');
        if (metaData != null) {
          final meta = jsonDecode(metaData);
          print('📄 Found session metadata: $meta');
          
          // ตรวจสอบความถูกต้องของข้อมูล
          if (meta['vehicleLicense'] == _selectedVehicle!.licenseNumber) {
            // โหลดเส้นทางที่บันทึกไว้
            if (meta['route'] != null && _selectedRoute == null) {
              setState(() {
                _selectedRoute = meta['route'];
              });
            }
          }
        } else {
          print('⚠️ No metadata found for session');
        }
        
        // โหลดข้อมูลเริ่มงาน
        final startWorkData = prefs.getString('${_currentWorkSessionKey}_start');
        if (startWorkData != null) {
          print('✅ Found start work data');
          final data = jsonDecode(startWorkData);
          _pendingStartWorkData = _restoreDataFromStorage(data);
          print('🔄 Restored start work data for session: $_currentWorkSessionKey');
          
          // เติมเลขไมล์ล่าสุดลงใน controller เพื่อให้สามารถกดส่งงานได้
          if (_pendingStartWorkData!['mileage'] != null) {
            _mileageController.text = _pendingStartWorkData!['mileage'].toString();
            print('📝 Set mileage controller to: ${_mileageController.text}');
          }
        } else {
          print('❌ No start work data found');
        }
        
        // โหลดข้อมูลส่งงาน
        final endWorkData = prefs.getString('${_currentWorkSessionKey}_end');
        if (endWorkData != null) {
          final data = jsonDecode(endWorkData);
          _pendingEndWorkData = _restoreDataFromStorage(data);
          print('Loaded end work data for session: $_currentWorkSessionKey');
          
          // ถ้ามีข้อมูลส่งงานแล้ว ให้เติมเลขไมล์ส่งงานลงใน controller
          if (_pendingEndWorkData!['mileage'] != null) {
            _mileageController.text = _pendingEndWorkData!['mileage'].toString();
            print('Set mileage controller to end work: ${_mileageController.text}');
          }
        }
        
        if (_pendingStartWorkData != null || _pendingEndWorkData != null) {
          if (mounted) {
            setState(() {
              // อัปเดต UI เพื่อแสดงสถานะ pending ที่โหลดกลับมา
              _isPendingDataLoaded = true;
              print('UI updated with pending data:');
              print('  - pendingStartWork: ${_pendingStartWorkData != null}');
              print('  - pendingEndWork: ${_pendingEndWorkData != null}');
            });
            // Force rebuild หลังจาก setState เสร็จ
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() {
                  // Force rebuild เพื่อให้แน่ใจว่า VehicleScheduleStatusWidget ได้รับค่าที่ถูกต้อง
                });
              }
            });
          }
          print('Session data loaded successfully');
        } else {
          if (mounted) {
            setState(() {
              _isPendingDataLoaded = true;
            });
          }
          print('No pending data found for current session');
        }
      }
    } catch (e) {
      print('Error loading pending data from storage: $e');
    }
  }

  // บันทึกข้อมูลเพิ่มเติม (ลายเซ็น, ตัวเลือก) ลง SharedPreferences
  Future<void> _saveAdditionalDataToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final memberId = widget.member.id;
      final vehicleLicense = _selectedVehicle?.licenseNumber ?? 'unknown';
      final route = _selectedRoute ?? 'unknown';
      
      // สร้าง key ที่เชื่อมโยงกับ member, รถ และเส้นทาง
      final keyPrefix = 'additional_${memberId}_${vehicleLicense}_$route';
      
      // บันทึกตัวเลือกที่พัก
      if (_accommodationOption != null) {
        await prefs.setString('${keyPrefix}_accommodation', _accommodationOption!);
      } else {
        await prefs.remove('${keyPrefix}_accommodation');
      }
      
      // บันทึกตัวเลือกส่งรูป
      if (_photoOption != null) {
        await prefs.setString('${keyPrefix}_photo', _photoOption!);
      } else {
        await prefs.remove('${keyPrefix}_photo');
      }
      
      // บันทึกลายเซ็น
      if (_signatureData != null && _signatureData!.isNotEmpty) {
        await prefs.setString('${keyPrefix}_signature', base64Encode(_signatureData!));
      } else {
        await prefs.remove('${keyPrefix}_signature');
      }
      
      print('Saved additional data to storage with key prefix: $keyPrefix');
    } catch (e) {
      print('Error saving additional data to storage: $e');
    }
  }

  // โหลดข้อมูลเพิ่มเติม (ลายเซ็น, ตัวเลือก) จาก SharedPreferences
  Future<void> _loadAdditionalDataFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final memberId = widget.member.id;
      final vehicleLicense = _selectedVehicle?.licenseNumber ?? 'unknown';
      final route = _selectedRoute ?? 'unknown';
      
      // สร้าง key ที่เชื่อมโยงกับ member, รถ และเส้นทาง
      final keyPrefix = 'additional_${memberId}_${vehicleLicense}_$route';
      
      // โหลดตัวเลือกที่พัก
      final accommodationOption = prefs.getString('${keyPrefix}_accommodation');
      if (accommodationOption != null) {
        _accommodationOption = accommodationOption;
      }
      
      // โหลดตัวเลือกส่งรูป
      final photoOption = prefs.getString('${keyPrefix}_photo');
      if (photoOption != null) {
        _photoOption = photoOption;
      }
      
      // โหลดลายเซ็น
      final signatureDataString = prefs.getString('${keyPrefix}_signature');
      if (signatureDataString != null && signatureDataString.isNotEmpty) {
        _signatureData = base64Decode(signatureDataString);
      }
      
      if (_accommodationOption != null || _photoOption != null || _signatureData != null) {
        setState(() {
          // อัปเดต UI เพื่อแสดงข้อมูลที่โหลดมา
        });
        print('Loaded additional data from storage with key prefix: $keyPrefix');
      }
    } catch (e) {
      print('Error loading additional data from storage: $e');
    }
  }

  // ลบข้อมูล pending ทั้งหมดจาก SharedPreferences (เฉพาะเมื่อบันทึกสำเร็จ)
  Future<void> _clearAllPendingDataFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      if (_currentWorkSessionKey == null) {
        print('No session key to clear');
        return;
      }

      print('Clearing all data for session: $_currentWorkSessionKey');
      
      // ลบข้อมูลเริ่มงาน/ส่งงาน
      await prefs.remove('${_currentWorkSessionKey}_start');
      await prefs.remove('${_currentWorkSessionKey}_end');
      
      // ลบข้อมูลเพิ่มเติม
      await prefs.remove('${_currentWorkSessionKey}_accommodation');
      await prefs.remove('${_currentWorkSessionKey}_photo');
      await prefs.remove('${_currentWorkSessionKey}_signature');
      
      // ลบ metadata
      await prefs.remove('${_currentWorkSessionKey}_meta');
      
      // ลบ session key
      _currentWorkSessionKey = null;
      
      print('All session data cleared successfully');
    } catch (e) {
      print('Error clearing all pending data from storage: $e');
    }
  }

  // ลบฟังก์ชันทดสอบออกแล้วเพื่อประสิทธิภาพ

  // ตรวจสอบว่า member มี role ที่สามารถเข้าถึงระบบตารางการเดินรถได้หรือไม่
  bool _canAccessSchedule() {
    // อนุญาตทั้ง 'user' (พนักงาน) และ 'admin' (ผู้ดูแลระบบ)
    return widget.member.role == UserRole.user || widget.member.role == UserRole.admin;
  }

  Future<void> _loadInitialData() async {
    print('🚀 Starting initial data load...');
    await _loadSelectedVehicle();
    print('✅ Vehicle loaded: ${_selectedVehicle?.licenseNumber}');
    await _loadSelectedRoute(); // โหลดเส้นทางที่เลือกไว้
    print('✅ Route loaded: $_selectedRoute');
    
    // ลบการแสดงข้อมูลดีบักเพื่อเพิ่มประสิทธิภาพ
    
    await _loadPendingDataFromStorage(); // โหลดข้อมูล pending จาก storage ก่อน
    print('✅ Pending data loaded');
    await _loadTodayScheduleData(); // โหลดข้อมูลตารางการเดินรถจาก Firebase หลัง
    print('✅ Today schedule loaded');
    // โหลดข้อมูลลายเซ็นและตัวเลือกต่างๆ จาก storage
    await _loadAdditionalDataFromStorage();
    print('✅ Additional data loaded');
    print('🎉 Initial data load completed!');
  }

  Future<void> _loadSelectedVehicle() async {
    try {
      setState(() {
        _isLoading = true;
      });

      // ดึงรถที่เลือกจาก VehicleSelectionService (คืนค่าเป็น vehicle ID)
      final selectedVehicleId = await _selectionService.getSelectedVehicle(widget.member.id);
      print('Selected vehicle ID from VehicleSelectionService: $selectedVehicleId');

      if (selectedVehicleId != null && selectedVehicleId.isNotEmpty) {
        // ดึงข้อมูล Vehicle object จาก VehicleService โดยใช้ vehicle ID
        final vehicles = await _vehicleService.getAllVehicles();
        Vehicle? selectedVehicle;
        
        try {
          selectedVehicle = vehicles.firstWhere(
            (vehicle) => vehicle.id == selectedVehicleId || vehicle.licenseNumber == selectedVehicleId,
          );
        } catch (e) {
          // ถ้าไม่พบรถที่ตรงกัน ให้เป็น null
          selectedVehicle = null;
        }

        if (selectedVehicle != null && mounted) {
          setState(() {
            _selectedVehicle = selectedVehicle;
            _isLoading = false;
          });
          print('Loaded selected vehicle: ${selectedVehicle.licenseNumber}');
        } else {
          // ถ้าไม่พบรถที่เลือก ให้ใช้รถคันแรก
          _useFallbackVehicle(vehicles);
        }
      } else {
        // ถ้าไม่มีรถที่เลือก ให้ดึงรถทั้งหมดและเลือกรถคันแรกที่ active เป็นค่าเริ่มต้น
        print('No selected vehicle, getting all vehicles as fallback');
        final vehicles = await _vehicleService.getAllVehicles();
        _useFallbackVehicle(vehicles);
      }
    } catch (e) {
      print('Error loading selected vehicle: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // บันทึกเส้นทางที่เลือกไว้
  Future<void> _saveSelectedRoute() async {
    if (_selectedRoute != null && _selectedVehicle != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final key = 'selected_route_${widget.member.id}_${_selectedVehicle!.licenseNumber}';
        await prefs.setString(key, _selectedRoute!);
        print('Saved selected route: $_selectedRoute for vehicle: ${_selectedVehicle!.licenseNumber}');
      } catch (e) {
        print('Error saving selected route: $e');
      }
    }
  }

  // โหลดเส้นทางที่เลือกไว้
  Future<void> _loadSelectedRoute() async {
    if (_selectedVehicle != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final key = 'selected_route_${widget.member.id}_${_selectedVehicle!.licenseNumber}';
        final savedRoute = prefs.getString(key);
        if (savedRoute != null && mounted) {
          setState(() {
            _selectedRoute = savedRoute;
          });
          print('Loaded selected route: $savedRoute for vehicle: ${_selectedVehicle!.licenseNumber}');
          // โหลดข้อมูลตารางการเดินรถหลังจากโหลดเส้นทาง
          await _loadTodayScheduleData();
        }
      } catch (e) {
        print('Error loading selected route: $e');
      }
    }
  }

  void _useFallbackVehicle(List<Vehicle> vehicles) {
    print('Using fallback vehicle from ${vehicles.length} available vehicles');
    
    if (vehicles.isNotEmpty) {
      final activeVehicle = vehicles.firstWhere(
        (vehicle) => vehicle.isActive,
        orElse: () => vehicles.first,
      );
      
      if (mounted) {
        setState(() {
          _selectedVehicle = activeVehicle;
          _isLoading = false;
        });
        print('Using fallback vehicle: ${activeVehicle.licenseNumber}');
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        print('No vehicles available');
      }
    }
  }





  Future<void> _loadTodayScheduleData() async {
    if (_selectedVehicle == null) return;

    try {
      // ใช้ getLatestSchedule แทน getTodaySchedule เพื่อไม่จำกัดวัน
      final latestData = await _scheduleService.getLatestSchedule(
        widget.member.id,
        _selectedVehicle!.id,
        _selectedRoute ?? 'unknown', // ใช้ default value ถ้าไม่มี route
      );

      if (mounted) {
        setState(() {
          _todaySchedule = latestData;
        });
      }
    } catch (e) {
      print('Error loading latest schedule data: $e');
      // ไม่แสดง error message เพราะไม่สำคัญมาก
      if (mounted) {
        setState(() {
          _todaySchedule = {'startWork': null, 'endWork': null};
        });
      }
    }
  }

  Future<void> _recordSchedule(VehicleScheduleType type) async {
    if (_selectedVehicle == null ||
        !_formKey.currentState!.validate()) {
      return;
    }

    if (_isLoading) return;

    // Parse mileage first to validate
    int mileage;
    try {
      if (_mileageController.text.isNotEmpty) {
        mileage = int.parse(_mileageController.text);
      } else if (type == VehicleScheduleType.endWork && _pendingStartWorkData != null) {
        // ถ้าเป็นการส่งงานและ mileage controller ว่าง ให้ใช้เลขไมล์จากเริ่มงาน
        mileage = _pendingStartWorkData!['mileage'] as int;
        _mileageController.text = mileage.toString(); // เติมลงใน controller ด้วย
        print('Using mileage from start work data: $mileage');
      } else {
        throw Exception('No mileage available');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('❌ กรุณากรอกเลขไมล์ที่ถูกต้อง'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    // แสดง loading dialog
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.black87,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.orange),
              const SizedBox(height: 16),
              Text(
                'กำลังเตรียมข้อมูล${type.typeDisplayName}...',
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'กำลังดึงตำแหน่ง GPS...',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (mounted && Navigator.canPop(context)) {
                  Navigator.of(context).pop();
                  setState(() {
                    _isLoading = false;
                  });
                }
              },
              child: const Text(
                'ยกเลิก',
                style: TextStyle(color: Colors.orange),
              ),
            ),
          ],
        ),
      );
    }

    try {
      // ลดเวลา timeout เพื่อป้องกันการค้าง
      final position = await _scheduleService.getCurrentLocation().timeout(
        const Duration(seconds: 15), // ลดจาก 30 เป็น 15 วินาที
        onTimeout: () {
          throw Exception('GPS timeout - ไม่สามารถหาตำแหน่งได้ภายในเวลาที่กำหนด');
        },
      );

      print('GPS Position obtained: ${position.latitude}, ${position.longitude}');

      // เก็บข้อมูลชั่วคราวแยกตามประเภท
      final scheduleData = {
        'type': type,
        'mileage': mileage,
        'position': position,
        'timestamp': DateTime.now(),
        'member': widget.member,
        'vehicle': _selectedVehicle!,
        'routeName': _selectedRoute ?? 'ไม่ระบุเส้นทาง', // ใช้ default ถ้าไม่มี route
      };
      
        if (type == VehicleScheduleType.startWork) {
          _pendingStartWorkData = scheduleData;
          print('Set _pendingStartWorkData: ${_pendingStartWorkData != null}');
        } else {
          _pendingEndWorkData = scheduleData;
          print('Set _pendingEndWorkData: ${_pendingEndWorkData != null}');
        }
        
        // บันทึกข้อมูล pending ลง SharedPreferences ทันที
        print('กำลังบันทึกข้อมูล pending...');
        await _savePendingDataToStorage();
        print('บันทึกข้อมูล pending เสร็จแล้ว');
        
        // ตรวจสอบว่าบันทึกจริงหรือไม่
        final prefs = await SharedPreferences.getInstance();
        final savedData = prefs.getString('${_currentWorkSessionKey}_${type == VehicleScheduleType.startWork ? 'start' : 'end'}');
        print('ตรวจสอบข้อมูลที่บันทึก: ${savedData != null ? 'มีข้อมูล' : 'ไม่มีข้อมูล'}');
        
        // แสดงรายการ keys ทั้งหมดที่มีใน SharedPreferences
        final allKeys = prefs.getKeys().where((key) => key.contains('work_session')).toList();
        print('Keys ทั้งหมด: $allKeys');
        
        // Force setState เพื่อให้ UI อัปเดต
        if (mounted) {
          setState(() {
            print('🔄 Force UI update after saving pending data');
          });
        }
        
      print('After setting pending data:');
      print('  _pendingStartWorkData: ${_pendingStartWorkData != null}');
      print('  _pendingEndWorkData: ${_pendingEndWorkData != null}');

      // ปิด loading dialog
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      // Clear form เฉพาะเมื่อเริ่มงาน ไม่เคลียร์เมื่อส่งงาน (เพื่อให้ยังใช้เลขไมล์เดิมได้)
      if (type == VehicleScheduleType.startWork) {
        _mileageController.clear();
      }

      if (mounted) {
        String message = type == VehicleScheduleType.startWork 
            ? '✅ บันทึกเริ่มงานแล้ว กรุณากดส่งงานเพื่อดำเนินการต่อ'
            : '✅ เตรียมข้อมูลส่งงานเรียบร้อย\nกรุณาเลือกตัวเลือกและเซ็นลายเซ็นก่อนบันทึก';
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: type == VehicleScheduleType.startWork ? Colors.green : Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('Error in _recordSchedule: $e');
      
      // ปิด loading dialog
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      String errorMessage = 'เกิดข้อผิดพลาด: $e';
      
      if (e.toString().contains('GPS timeout') || e.toString().contains('TimeoutException')) {
        errorMessage = 'หมดเวลารอ GPS กรุณาตรวจสอบสัญญาณและลองใหม่';
      } else if (e.toString().contains('location') || e.toString().contains('GPS')) {
        errorMessage = 'ไม่สามารถรับตำแหน่ง GPS ได้ กรุณาเปิด GPS และลองใหม่';
      } else if (e.toString().contains('permission')) {
        errorMessage = 'กรุณาอนุญาตการเข้าถึงตำแหน่งในการตั้งค่า';
      } else if (e.toString().contains('network')) {
        errorMessage = 'ปัญหาเครือข่าย กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ต';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'ลองใหม่',
              textColor: Colors.white,
              onPressed: () {
                // ใส่เลขไมล์กลับ
                _mileageController.text = mileage.toString();
                _recordSchedule(type);
              },
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  bool _canStartWork() {
    // Admin ไม่สามารถใช้งานปุ่มได้
    if (widget.member.role == UserRole.admin) return false;
    
    return _selectedVehicle != null &&
        ((_todaySchedule['startWork'] == null && _todaySchedule['endWork'] == null) || // ยังไม่มีข้อมูลเลย หรือ
         (_todaySchedule['startWork'] != null && _todaySchedule['endWork'] != null)) && // มีข้อมูลครบรอบแล้ว (สามารถเริ่มรอบใหม่)
        _mileageController.text.isNotEmpty &&
        !_isLoading && // ป้องกันการกดเมื่อกำลัง loading
        _pendingStartWorkData == null; // ป้องกันการกดซ้ำเริ่มงาน
  }

  bool _canEndWork() {
    // Admin ไม่สามารถใช้งานปุ่มได้
    if (widget.member.role == UserRole.admin) return false;
    
    return _selectedVehicle != null &&
        _pendingStartWorkData != null && // ต้องกดเริ่มงานแล้ว
        _pendingEndWorkData == null && // และยังไม่ได้กดส่งงาน
        (_mileageController.text.isNotEmpty || _pendingStartWorkData != null) && // มีเลขไมล์ หรือ มีข้อมูลเริ่มงานแล้ว
        !_isLoading; // ป้องกันการกดเมื่อกำลัง loading
  }

  Future<void> _saveAdditionalData() async {
    if (_isSavingData) return;

    print('🔍 _saveAdditionalData() เริ่มตรวจสอบข้อมูล...');
    
    // ตรวจสอบว่ามีข้อมูลครบถ้วน (เริ่มงาน + ส่งงาน + ลายเซ็น)
    if (_pendingStartWorkData == null || _pendingEndWorkData == null) {
      print('❌ ข้อมูลไม่ครบ: startWork=${_pendingStartWorkData != null}, endWork=${_pendingEndWorkData != null}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณากดเริ่มงานและส่งงานก่อนบันทึกข้อมูล'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // ตรวจสอบว่ามีลายเซ็นหรือไม่
    if (_signatureData == null || _signatureData!.isEmpty) {
      print('❌ ไม่มีลายเซ็น: signatureData=${_signatureData?.length ?? 0} bytes');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณาเซ็นลายเซ็นก่อนบันทึกข้อมูล'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    print('✅ ข้อมูลครบถ้วน เริ่มบันทึก...');
    print('   startWork: ✅');
    print('   endWork: ✅');
    print('   signature: ✅ (${_signatureData!.length} bytes)');

    setState(() {
      _isSavingData = true;
    });

    try {
      // บันทึกข้อมูลการเริ่มงานลง VehicleSchedule
      await _scheduleService.recordSchedule(
        member: _pendingStartWorkData!['member'],
        vehicle: _pendingStartWorkData!['vehicle'],
        routeName: _pendingStartWorkData!['routeName'],
        type: _pendingStartWorkData!['type'],
        mileage: _pendingStartWorkData!['mileage'],
        position: _pendingStartWorkData!['position'],
        notes: null,
      );

      // บันทึกข้อมูลการส่งงานลง VehicleSchedule
      await _scheduleService.recordSchedule(
        member: _pendingEndWorkData!['member'],
        vehicle: _pendingEndWorkData!['vehicle'],
        routeName: _pendingEndWorkData!['routeName'],
        type: _pendingEndWorkData!['type'],
        mileage: _pendingEndWorkData!['mileage'],
        position: _pendingEndWorkData!['position'],
        notes: null,
      );

      // เตรียมข้อมูลสำหรับบันทึกแบบ array
      final now = DateTime.now();
      final dateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      
      print('🔧 เตรียมข้อมูลสำหรับ Firestore...');
      
      // ตรวจสอบและทำความสะอาดข้อมูล
      String? safeAccommodation = _accommodationOption?.trim();
      String? safePhotoOption = _photoOption?.trim();
      String? safeVehicleId = _selectedVehicle?.id.trim();
      String? safeVehicleLicense = _selectedVehicle?.licenseNumber.trim();
      String? safeRoute = _selectedRoute?.trim();
      
      // ตรวจสอบขนาดลายเซ็นและลดขนาดหากจำเป็น
      String signatureData;
      if (_signatureData!.length > 1000000) { // หากใหญ่กว่า 1MB
        print('⚠️ ลายเซ็นมีขนาดใหญ่ (${_signatureData!.length} bytes) - ข้ามการบันทึก');
        signatureData = 'SIGNATURE_TOO_LARGE_${_signatureData!.length}_BYTES';
      } else {
        signatureData = base64Encode(_signatureData!);
        print('✅ ลายเซ็นขนาด: ${_signatureData!.length} bytes');
      }
      
      // สร้างข้อมูลการทำงานครั้งใหม่
      Map<String, dynamic> workSessionData = {
        'sessionId': 'session_${DateTime.now().millisecondsSinceEpoch}',
        'memberId': widget.member.id,
        'startWorkMileage': _pendingStartWorkData!['mileage'] ?? 0,
        'endWorkMileage': _pendingEndWorkData!['mileage'] ?? 0,
        'totalMileage': (_pendingEndWorkData!['mileage'] ?? 0) - (_pendingStartWorkData!['mileage'] ?? 0),
        'startWorkLocation': {
          'latitude': _pendingStartWorkData!['position']?.latitude ?? 0.0,
          'longitude': _pendingStartWorkData!['position']?.longitude ?? 0.0,
        },
        'endWorkLocation': {
          'latitude': _pendingEndWorkData!['position']?.latitude ?? 0.0,
          'longitude': _pendingEndWorkData!['position']?.longitude ?? 0.0,
        },
        'startWorkTimestamp': _pendingStartWorkData!['timestamp']?.toIso8601String() ?? DateTime.now().toIso8601String(),
        'endWorkTimestamp': _pendingEndWorkData!['timestamp']?.toIso8601String() ?? DateTime.now().toIso8601String(),
        'accommodation': safeAccommodation,
        'photoSubmission': safePhotoOption,
        'signatureImageData': signatureData,
        'vehicleId': safeVehicleId,
        'vehicleLicense': safeVehicleLicense,
        'route': safeRoute,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      print('📊 ข้อมูลที่เตรียมส่ง Firestore:');
      print('  sessionId: ${workSessionData['sessionId']}');
      print('  memberId: ${workSessionData['memberId']}');
      print('  vehicleId: ${workSessionData['vehicleId']}');
      print('  route: ${workSessionData['route']}');
      print('  startMileage: ${workSessionData['startWorkMileage']}');
      print('  endMileage: ${workSessionData['endWorkMileage']}');
      print('  signatureData length: ${signatureData.length} chars');
      print('  accommodation: ${workSessionData['accommodation']}');
      print('  photoSubmission: ${workSessionData['photoSubmission']}');

      // อ้างอิงไปยัง document ของวันที่
      final docRef = FirebaseFirestore.instance
          .collection('Logistics')
          .doc('schedule')
          .collection(widget.member.id)
          .doc(dateKey);

      print('🔥 เริ่มบันทึกข้อมูลลง Firestore...');
      print('📍 Document path: Logistics/schedule/${widget.member.id}/$dateKey');
      
      try {
        // เพิ่ม timeout สำหรับ Firestore transaction
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          print('⚡ เริ่ม Firestore transaction...');
          
          try {
            DocumentSnapshot docSnapshot = await transaction.get(docRef);
            
            if (docSnapshot.exists) {
              print('📝 Document มีอยู่แล้ว - อัปเดต array');
              
              // ตรวจสอบข้อมูลที่มีอยู่
              Map<String, dynamic>? existingData = docSnapshot.data() as Map<String, dynamic>?;
              List<dynamic> existingSessions = existingData?['workSessions'] ?? [];
              
              print('📊 มี workSessions อยู่แล้ว: ${existingSessions.length} รายการ');
              
              // เพิ่มข้อมูลใหม่เข้าไปใน array ที่มีอยู่
              transaction.update(docRef, {
                'workSessions': FieldValue.arrayUnion([workSessionData]),
                'totalSessions': FieldValue.increment(1),
                'lastUpdated': FieldValue.serverTimestamp(),
              });
            } else {
              print('📄 Document ไม่มี - สร้างใหม่');
              // สร้าง document ใหม่พร้อม array แรก
              transaction.set(docRef, {
                'date': dateKey,
                'memberId': widget.member.id,
                'workSessions': [workSessionData],
                'totalSessions': 1,
                'createdAt': FieldValue.serverTimestamp(),
                'lastUpdated': FieldValue.serverTimestamp(),
              });
            }
            print('✅ Transaction เสร็จสิ้น');
          } catch (transactionError) {
            print('❌ Transaction Error: $transactionError');
            throw transactionError;
          }
        }).timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw Exception('Firestore transaction timeout');
          },
        );
        
        print('🎯 Firestore transaction สำเร็จ!');
      } catch (firestoreError) {
        print('❌ Firestore Error: $firestoreError');
        
        // ลองบันทึกแบบง่ายๆ แทน (fallback)
        try {
          print('🔄 ลองบันทึกแบบ fallback...');
          
          // สร้าง document ID ที่ unique
          final fallbackDocId = '${dateKey}_${DateTime.now().millisecondsSinceEpoch}';
          
          await FirebaseFirestore.instance
              .collection('Logistics')
              .doc('schedule')
              .collection(widget.member.id)
              .doc(fallbackDocId)
              .set({
            'date': dateKey,
            'memberId': widget.member.id,
            'sessionData': workSessionData,
            'createdAt': FieldValue.serverTimestamp(),
            'fallbackSave': true,
          });
          
          print('✅ Fallback save สำเร็จ!');
        } catch (fallbackError) {
          print('❌ Fallback save ล้มเหลว: $fallbackError');
          throw Exception('Failed to save to Firestore (main and fallback failed): $firestoreError');
        }
      }

      print('✅ บันทึกข้อมูลครบรอบสำเร็จ (${workSessionData['sessionId']})');
      print('🚀 เริ่มกระบวนการล้างข้อมูลและอัปเดต UI...');

      // ขั้นตอน 1: เคลียร์ข้อมูล pending จาก SharedPreferences ก่อน
      print('🧹 กำลังเคลียร์ข้อมูล pending จาก SharedPreferences...');
      try {
        await _clearAllPendingDataFromStorage();
        print('✅ เคลียร์ข้อมูล pending เสร็จสิ้น');
      } catch (clearError) {
        print('❌ เกิดข้อผิดพลาดในการเคลียร์ SharedPreferences: $clearError');
        throw Exception('Failed to clear SharedPreferences: $clearError');
      }

      // ขั้นตอน 2: เคลียร์ state variables
      if (mounted) {
        print('🔄 กำลังอัปเดต UI state...');
        try {
          setState(() {
            // เคลียร์ข้อมูลรอบันทึก
            _pendingStartWorkData = null;
            _pendingEndWorkData = null;
            
            // เคลียร์ตัวเลือกพิเศษ
            _accommodationOption = null;
            _photoOption = null;
            
            // เคลียร์ลายเซ็น
            _signatureData = null;
            
            // เคลียร์เลขไมล์
            _mileageController.clear();
            
            print('✅ อัปเดต UI state เสร็จสิ้น');
          });
        } catch (setStateError) {
          print('❌ เกิดข้อผิดพลาดใน setState: $setStateError');
          throw Exception('Failed to update UI state: $setStateError');
        }

        // ขั้นตอน 3: โหลดข้อมูลใหม่จาก Firebase
        print('📊 กำลังโหลดข้อมูลใหม่จาก Firebase...');
        try {
          await _loadTodayScheduleData();
          print('✅ โหลดข้อมูลใหม่เสร็จสิ้น');
        } catch (loadError) {
          print('❌ เกิดข้อผิดพลาดในการโหลดข้อมูล: $loadError');
          // ไม่ throw error ที่นี่เพราะไม่จำเป็น
        }

        // ขั้นตอน 4: แสดงข้อความสำเร็จ
        print('🎉 แสดงข้อความสำเร็จ...');
        try {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ บันทึกการทำงานครบรอบสำเร็จ'),
              backgroundColor: Colors.green,
            ),
          );
          print('✅ แสดง SnackBar สำเร็จ');
        } catch (snackBarError) {
          print('❌ เกิดข้อผิดพลาดในการแสดง SnackBar: $snackBarError');
        }
        
        print('🎉 กระบวนการบันทึกและล้างข้อมูลเสร็จสมบูรณ์!');
      } else {
        print('⚠️ Widget ไม่ mounted - ข้ามการอัปเดต UI');
      }
    } catch (e, stackTrace) {
      print('❌ เกิดข้อผิดพลาดใน _saveAdditionalData: $e');
      print('🔍 Stack trace: $stackTrace');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      print('🏁 เข้า finally block - รีเซ็ต _isSavingData เป็น false');
      if (mounted) {
        setState(() {
          _isSavingData = false;
        });
        print('✅ รีเซ็ต _isSavingData = false เสร็จสิ้น');
      } else {
        print('⚠️ Widget ไม่ mounted ใน finally block');
      }
      print('🏁 _saveAdditionalData จบการทำงาน');
    }
  }

  // เปิด dialog สำหรับเซ็นลายเซ็น
  Future<void> _openSignatureDialog() async {
    try {
      print('Opening signature dialog...');
      
      // ใช้ showDialog แทน Navigator.push เพื่อความปลอดภัย
      final Uint8List? signatureBytes = await showDialog<Uint8List>(
        context: context,
        barrierDismissible: true,
        builder: (BuildContext dialogContext) {
          return SimpleSignatureDialog(
            onSignatureComplete: (Uint8List bytes) {
              print('Signature completed: ${bytes.length} bytes');
              Navigator.of(dialogContext).pop(bytes);
            },
            onCancel: () {
              print('Signature cancelled');
              Navigator.of(dialogContext).pop(null);
            },
          );
        },
      );
      
      print('Dialog result: ${signatureBytes?.length ?? 'null'} bytes');
      
      if (mounted && signatureBytes != null && signatureBytes.isNotEmpty) {
        setState(() {
          _signatureData = signatureBytes;
        });
        // บันทึกลายเซ็นทันที
        await _saveAdditionalDataToStorage();
        print('Signature data set successfully: ${_signatureData?.length} bytes');
      } else {
        print('No signature data received or user cancelled');
      }
    } catch (e) {
      print('Error in signature dialog: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการเซ็นลายเซ็น: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ฟังก์ชันสำหรับตรวจสอบว่าสามารถบันทึกข้อมูลได้หรือไม่
  bool _canSaveData() {
    // ตรวจสอบแต่ละเงื่อนไขอย่างละเอียด
    final notSaving = !_isSavingData;
    final notAdmin = widget.member.role != UserRole.admin;
    final hasStartWork = _pendingStartWorkData != null;
    final hasEndWork = _pendingEndWorkData != null;
    final hasSignature = _signatureData != null && _signatureData!.isNotEmpty;
    
    final result = notSaving && notAdmin && hasStartWork && hasEndWork && hasSignature;
    
    print('🔍 _canSaveData() detailed check:');
    print('  !_isSavingData: $notSaving');
    print('  role != admin: $notAdmin (current role: ${widget.member.role})');
    print('  has start work: $hasStartWork');
    print('  has end work: $hasEndWork');
    print('  has signature: $hasSignature (signature bytes: ${_signatureData?.length ?? 0})');
    print('  FINAL RESULT: $result');
    
    // ถ้า result เป็น false ให้บอกเหตุผล
    if (!result) {
      List<String> missingItems = [];
      if (!notSaving) missingItems.add('กำลังบันทึกอยู่');
      if (!notAdmin) missingItems.add('Admin ไม่สามารถบันทึกได้');
      if (!hasStartWork) missingItems.add('ไม่มีข้อมูลเริ่มงาน');
      if (!hasEndWork) missingItems.add('ไม่มีข้อมูลส่งงาน');
      if (!hasSignature) missingItems.add('ไม่มีลายเซ็น');
      
      print('❌ ไม่สามารถบันทึกได้เพราะ: ${missingItems.join(', ')}');
    } else {
      print('✅ พร้อมบันทึกข้อมูล!');
    }
    
    return result;
  }

  // ฟังก์ชันสำหรับสร้างข้อความแสดงสถานะข้อมูลรอบันทึก
  String _buildPendingDataMessage() {
    if (_pendingStartWorkData != null && _pendingEndWorkData != null) {
      return 'มีข้อมูลเริ่มงานและส่งงานรอการบันทึก (ครบรอบ)';
    } else if (_pendingStartWorkData != null) {
      return 'มีข้อมูลเริ่มงานแล้ว - กรุณากดส่งงานเพื่อครบรอบ';
    } else if (_pendingEndWorkData != null) {
      return 'มีข้อมูลส่งงานแล้ว - กรุณากดเริ่มงานเพื่อครบรอบ';
    }
    return 'มีข้อมูลรอการบันทึก';
  }

  // ฟังก์ชันสำหรับสร้างข้อความแนะนำขั้นตอนถัดไป
  String _buildNextStepMessage() {
    if (_pendingStartWorkData != null && _pendingEndWorkData != null) {
      return 'กรุณาเลือกตัวเลือกและเซ็นลายเซ็นเพื่อบันทึกงานครบรอบ';
    } else if (_pendingStartWorkData != null) {
      return 'กรุณากดส่งงานเพื่อครบรอบก่อนบันทึก';
    } else if (_pendingEndWorkData != null) {
      return 'กรุณากดเริ่มงานเพื่อครบรอบก่อนบันทึก';
    }
    return 'กรุณาทำให้ครบรอบ (เริ่มงาน + ส่งงาน) และเซ็นลายเซ็นก่อนบันทึก';
  }

  @override
  Widget build(BuildContext context) {
    // ตรวจสอบสิทธิ์การเข้าถึง
    if (!_canAccessSchedule()) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            'ตารางการเดินรถ',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu, color: Colors.white),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
        ),
        drawer: AppDrawer(member: widget.member),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: GlassContainer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.block,
                        size: 80,
                        color: Colors.red.withOpacity(0.7),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'ไม่มีสิทธิ์เข้าถึง',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'ระบบตารางการเดินรถสำหรับพนักงานเท่านั้น',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.white.withOpacity(0.8),
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Role ปัจจุบัน: ${widget.member.role.toString().split('.').last}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withOpacity(0.6),
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () => Scaffold.of(context).openDrawer(),
                        icon: const Icon(Icons.menu),
                        label: const Text('เมนู'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange.withOpacity(0.8),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return BackgroundGradient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            'ตารางการเดินรถ',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          elevation: 0,
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          actions: [
            // แสดงปุ่ม Export เฉพาะ Admin
            if (widget.member.role == UserRole.admin) ...[
              IconButton(
                icon: const Icon(Icons.file_download),
                tooltip: 'ส่งออกข้อมูล Excel',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => const ScheduleExportDialog(),
                  );
                },
              ),
            ],
          ],
        ),
        drawer: AppDrawer(member: widget.member),
        body: SafeArea(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  GlassContainer(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Icon(Icons.schedule, size: 48, color: Colors.white),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ตารางการเดินรถ',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                  Text(
                                    'พนักงาน: ${widget.member.id}',
                                    style: Theme.of(context).textTheme.bodyLarge
                                        ?.copyWith(
                                          color: Colors.white.withOpacity(0.8),
                                        ),
                                  ),
                                  Text(
                                    'วันที่: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
                                    style: Theme.of(context).textTheme.bodyMedium
                                        ?.copyWith(
                                          color: Colors.white.withOpacity(0.6),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        
                        // แสดงข้อความเตือนสำหรับ Admin
                        if (widget.member.role == UserRole.admin) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.blue.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.blue,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'โหมดผู้ดูแลระบบ - สามารถดูข้อมูลได้อย่างเดียว',
                                    style: TextStyle(
                                      color: Colors.blue,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // แสดงข้อมูลรถที่เลือกไว้แล้ว
                  if (_selectedVehicle != null) ...[
                    GlassContainer(
                      child: Row(
                        children: [
                          Icon(
                            Icons.directions_car,
                            size: 32,
                            color: Colors.orange,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'รถที่ใช้งาน',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_selectedVehicle!.licenseNumber}',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: Colors.orange,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_selectedVehicle!.vehicleType ?? 'ไม่ระบุประเภท'}',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: Colors.white.withOpacity(0.7),
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.green.withOpacity(0.5),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              'พร้อมใช้งาน',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Route Selection
                    RouteSelectionWidget(
                      selectedRoute: _selectedRoute,
                      onChanged: (route) async {
                        setState(() {
                          _selectedRoute = route;
                        });
                        // บันทึกเส้นทางที่เลือกทันที
                        await _saveSelectedRoute();
                        if (route != null) {
                          await _loadTodayScheduleData();
                          // โหลดข้อมูล pending สำหรับรถและเส้นทางใหม่
                          await _loadPendingDataFromStorage();
                          await _loadAdditionalDataFromStorage();
                        }
                      },
                    ),

                    const SizedBox(height: 24),

                    // Today's Status (แสดงเฉพาะเมื่อเลือกรถแล้ว และโหลดข้อมูล pending เสร็จแล้ว)
                    if (_selectedVehicle != null && _isPendingDataLoaded) ...[
                      // Debug logs สำหรับตรวจสอบสถานะ
                      Builder(
                        builder: (context) {
                          print('=== UI Rendering Status ===');
                          print('_pendingStartWorkData: ${_pendingStartWorkData != null}');
                          print('_pendingEndWorkData: ${_pendingEndWorkData != null}');
                          print('_todaySchedule startWork: ${_todaySchedule['startWork'] != null}');
                          print('_todaySchedule endWork: ${_todaySchedule['endWork'] != null}');
                          if (_todaySchedule['startWork'] != null) {
                            print('startWork timestamp: ${_todaySchedule['startWork']?.timestamp}');
                          }
                          if (_todaySchedule['endWork'] != null) {
                            print('endWork timestamp: ${_todaySchedule['endWork']?.timestamp}');
                          }
                          print('_isPendingDataLoaded: $_isPendingDataLoaded');
                          print('========================');
                          return const SizedBox.shrink();
                        },
                      ),
                      VehicleScheduleStatusWidget(
                        startWork: _todaySchedule['startWork'],
                        endWork: _todaySchedule['endWork'],
                        hasPendingStartWork: _pendingStartWorkData != null,
                        hasPendingEndWork: _pendingEndWorkData != null,
                      ),

                      const SizedBox(height: 24),

                      // แสดงสถานะข้อมูลที่รอบันทึก
                      if (_pendingStartWorkData != null || _pendingEndWorkData != null) ...[
                        GlassContainer(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.orange.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.pending_actions,
                                  color: Colors.orange,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'ข้อมูลรอบันทึก',
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                          color: Colors.orange,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _buildPendingDataMessage(),
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          color: Colors.white.withOpacity(0.8),
                                        ),
                                      ),
                                      Text(
                                        _buildNextStepMessage(),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: Colors.white.withOpacity(0.6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],

                      // Mileage Input
                      ScheduleMileageInputWidget(
                        controller: _mileageController,
                        label: 'เลขไมล์รถ',
                        isReadOnly: widget.member.role == UserRole.admin,
                      ),

                      const SizedBox(height: 24),

                      // Action Buttons
                      GlassContainer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ดำเนินการ',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 16),

                            // Start Work Button
                            VehicleScheduleButton(
                              type: VehicleScheduleType.startWork,
                              isEnabled: _canStartWork(),
                              isLoading: _isLoading,
                              onPressed: () => _recordSchedule(
                                VehicleScheduleType.startWork,
                              ),
                            ),

                            const SizedBox(height: 12),

                            // End Work Button
                            VehicleScheduleButton(
                              type: VehicleScheduleType.endWork,
                              isEnabled: _canEndWork(),
                              isLoading: _isLoading,
                              onPressed: () =>
                                  _recordSchedule(VehicleScheduleType.endWork),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Additional Options (แยกเป็นกล่องใหม่)
                      AdditionalOptionsWidget(
                        accommodationOption: _accommodationOption,
                        photoOption: _photoOption,
                        onAccommodationChanged: (value) {
                          setState(() {
                            _accommodationOption = value;
                          });
                          _saveAdditionalDataToStorage(); // บันทึกทันที
                        },
                        onPhotoChanged: (value) {
                          setState(() {
                            _photoOption = value;
                          });
                          _saveAdditionalDataToStorage(); // บันทึกทันที
                        },
                        isReadOnly: widget.member.role == UserRole.admin,
                      ),

                      const SizedBox(height: 24),

                      // Signature Section (สร้างใหม่)
                      GlassContainer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ลายเซ็น',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // Signature Button
                            Container(
                              width: double.infinity,
                              height: 120,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.3),
                                  width: 1,
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: widget.member.role == UserRole.admin ? null : _openSignatureDialog,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (_signatureData != null) ...[
                                          // แสดงไอคอนเมื่อมีลายเซ็นแล้ว
                                          Icon(
                                            Icons.check_circle,
                                            size: 48,
                                            color: Colors.green,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'ลายเซ็นเรียบร้อยแล้ว',
                                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                              color: Colors.green,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'แตะเพื่อเซ็นใหม่',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: Colors.white.withOpacity(0.7),
                                            ),
                                          ),
                                        ] else ...[
                                          // แสดงไอคอนเมื่อยังไม่มีลายเซ็น
                                          Icon(
                                            Icons.edit,
                                            size: 48,
                                            color: Colors.orange,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'แตะเพื่อเซ็นลายเซ็น',
                                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'จำเป็นสำหรับการบันทึกข้อมูล',
                                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: Colors.white.withOpacity(0.7),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Save Data Button (แยกเป็นกล่องใหม่)
                      SaveDataButtonWidget(
                        isEnabled: _canSaveData(),
                        isLoading: _isSavingData,
                        onPressed: _saveAdditionalData,
                      ),
                    ] else if (_selectedVehicle != null && !_isPendingDataLoaded) ...[
                      // แสดง loading ขณะรอข้อมูล pending
                      GlassContainer(
                        child: Column(
                          children: [
                            const CircularProgressIndicator(color: Colors.orange),
                            const SizedBox(height: 16),
                            Text(
                              'กำลังโหลดข้อมูลการทำงาน...',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: Colors.white.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ] else if (!_isLoading) ...[
                    // แสดงข้อความเมื่อไม่มีรถที่เลือก
                    GlassContainer(
                      child: Column(
                        children: [
                          Icon(
                            Icons.warning_outlined,
                            size: 64,
                            color: Colors.orange.withOpacity(0.7),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'ไม่พบรถที่เลือกไว้',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'กรุณาเลือกรถในหน้าหลักก่อนใช้งาน\nระบบตารางการเดินรถ',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Colors.white.withOpacity(0.7),
                                ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => Scaffold.of(context).openDrawer(),
                            icon: const Icon(Icons.menu),
                            label: const Text('เมนู'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.withOpacity(0.8),
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // แสดง loading
                    const Center(
                      child: CircularProgressIndicator(color: Colors.orange),
                    ),
                  ],

                  // เพิ่มพื้นที่ด้านล่างเพื่อป้องกันแถบดำ
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ),
      ),
    ),    
    );
  }
}
