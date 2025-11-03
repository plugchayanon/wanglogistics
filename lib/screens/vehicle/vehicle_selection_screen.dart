import 'package:flutter/material.dart';
import '../../models/member.dart';
import '../../services/vehicle_service.dart';
import '../../services/vehicle_selection_service.dart';
import '../../services/route_service.dart';
import '../../widgets/common/glass_dropdown.dart';
import '../user_main_screen.dart';

class VehicleSelectionScreen extends StatefulWidget {
  final Member member;
  final bool forceSelection; // เพิ่ม parameter เพื่อบังคับให้เลือกใหม่

  const VehicleSelectionScreen({
    super.key,
    required this.member,
    this.forceSelection = false, // default เป็น false
  });

  @override
  State<VehicleSelectionScreen> createState() => _VehicleSelectionScreenState();
}

class _VehicleSelectionScreenState extends State<VehicleSelectionScreen> {
  final VehicleService _vehicleService = VehicleService();
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  final RouteService _routeService = RouteService();

  List<String> _availableVehicles = [];
  List<String> _availableRoutes = [];

  String? _selectedVehicle;
  String? _selectedMainRoute;    // เส้นทางหลัก
  String? _selectedSubRoute1;    // เส้นทางรอง 1
  String? _selectedSubRoute2;    // เส้นทางรอง 2
  String? _selectedSubRoute3;    // เส้นทางรอง 3

  bool _isLoading = true;
  bool _isSubmitting = false;
  
  // ✅ เพิ่มตัวแปรสำหรับบังคับ rebuild widgets
  Key _formKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      print('VehicleSelectionScreen: Loading data...');

      // โหลดข้อมูลทะเบียนรถ
      final vehicles = await _vehicleService.getAllLicenseNumbers();

      // โหลดข้อมูล routes จาก Firestore
      List<String> routeNames = [];
      try {
        final routes = await _routeService.getRoutesFromFirestore();

        if (routes.isNotEmpty) {
          // แปลง routes เป็น List<String> โดยใช้ ms_name
          routeNames = routes.map((route) {
            if (route.msName.isNotEmpty) {
              return '${route.msCode} - ${route.msName}';
            } else {
              return route.msCode;
            }
          }).toList();
        } else {
          // ถ้าไม่มีข้อมูลใน Firestore ให้แสดงข้อความแจ้งเตือน
          print('VehicleSelectionScreen: No routes found in Firestore');
          routeNames = ['ไม่พบข้อมูลเส้นทาง - กรุณาซิงค์ข้อมูลก่อน'];
        }
      } catch (routeError) {
        print('VehicleSelectionScreen: Error loading routes: $routeError');
        routeNames = ['เกิดข้อผิดพลาดในการโหลดเส้นทาง'];
      }

      // โหลดข้อมูลการเลือกที่บันทึกไว้ก่อนหน้า
      String? savedVehicle;
      String? savedMainRoute;
      String? savedSubRoute1;
      String? savedSubRoute2;
      String? savedSubRoute3;
      try {
        savedVehicle = await _selectionService.getSelectedVehicle(
          widget.member.id,
        );
        savedMainRoute = await _selectionService.getSelectedRoute(widget.member.id);
        
        // โหลดเส้นทางรองจาก shared preferences
        try {
          savedSubRoute1 = await _selectionService.getSelectedSubRoute1(widget.member.id);
          savedSubRoute2 = await _selectionService.getSelectedSubRoute2(widget.member.id);
          savedSubRoute3 = await _selectionService.getSelectedSubRoute3(widget.member.id);
        } catch (e) {
          print('Loading sub routes error: $e');
        }

        // ตรวจสอบว่าค่าที่บันทึกไว้ยังมีอยู่ในรายการหรือไม่
        if (savedVehicle != null && !vehicles.contains(savedVehicle)) {
          print(
            'VehicleSelectionScreen: Saved vehicle $savedVehicle no longer available',
          );
          savedVehicle = null;
        }

        if (savedMainRoute != null && !routeNames.contains(savedMainRoute)) {
          print(
            'VehicleSelectionScreen: Saved main route $savedMainRoute no longer available',
          );
          savedMainRoute = null;
        }

        print(
          'VehicleSelectionScreen: Loaded saved selections - Vehicle: $savedVehicle, Main Route: $savedMainRoute',
        );

        // ถ้ามีข้อมูลการเลือกครบถ้วนและเป็นข้อมูลที่ถูกต้อง และไม่ได้บังคับให้เลือกใหม่ ให้ข้ามไปหน้า MainScreen ทันที
        if (!widget.forceSelection &&
            savedVehicle != null &&
            savedMainRoute != null &&
            !savedMainRoute.contains('ไม่พบข้อมูลเส้นทาง') &&
            !savedMainRoute.contains('เกิดข้อผิดพลาด')) {
          print(
            'VehicleSelectionScreen: Auto-navigating to MainScreen with saved selections',
          );

          if (mounted) {
            // แสดง loading ชั่วคราว
            setState(() {
              _selectedVehicle = savedVehicle;
              _selectedMainRoute = savedMainRoute;
              _selectedSubRoute1 = savedSubRoute1;
              _selectedSubRoute2 = savedSubRoute2;
              _selectedSubRoute3 = savedSubRoute3;
              _isLoading = true;
            });

            // รอสักครู่เพื่อให้ UI อัปเดต แล้วไปหน้า MainScreen
            await Future.delayed(const Duration(milliseconds: 50));

            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => MainScreen(member: widget.member),
                ),
              );
            }
          }
          return; // ออกจากฟังก์ชันเพื่อไม่ให้ทำงานต่อ
        }
      } catch (e) {
        print('VehicleSelectionScreen: Error loading saved selections: $e');
        savedVehicle = null;
        savedMainRoute = null;
        savedSubRoute1 = null;
        savedSubRoute2 = null;
        savedSubRoute3 = null;
      }

      if (mounted) {
        setState(() {
          _availableVehicles = vehicles;
          _availableRoutes = routeNames;
          _selectedVehicle = savedVehicle;
          _selectedMainRoute = savedMainRoute;
          _selectedSubRoute1 = savedSubRoute1;
          _selectedSubRoute2 = savedSubRoute2;
          _selectedSubRoute3 = savedSubRoute3;
          _isLoading = false;
        });

        print(
          'VehicleSelectionScreen: Loaded ${vehicles.length} vehicles and ${routeNames.length} routes',
        );
        print(
          'VehicleSelectionScreen: Restored saved selections - Vehicle: $savedVehicle, Main Route: $savedMainRoute',
        );
      }
    } catch (e) {
      print('VehicleSelectionScreen: Error loading data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการโหลดข้อมูล: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _proceedToMainScreen() async {
    if (_selectedVehicle == null || _selectedMainRoute == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณาเลือกทะเบียนรถและเส้นทางหลัก'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // ตรวจสอบว่าเส้นทางหลักที่เลือกไม่ใช่ข้อความ error
    if (_selectedMainRoute!.contains('ไม่พบข้อมูลเส้นทาง') ||
        _selectedMainRoute!.contains('เกิดข้อผิดพลาด')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณาซิงค์ข้อมูลเส้นทางก่อนใช้งาน'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // แยก route code จาก route name (เช่น "L1-1 - กรุงเทพ - ชลบุรี" -> "L1-1")
      String mainRouteCode = _selectedMainRoute!;
      if (_selectedMainRoute!.contains(' - ')) {
        mainRouteCode = _selectedMainRoute!.split(' - ')[0];
      }

      // แยก route codes สำหรับเส้นทางรอง
      String? subRoute1Code, subRoute2Code, subRoute3Code;
      
      if (_selectedSubRoute1 != null && _selectedSubRoute1!.isNotEmpty) {
        subRoute1Code = _selectedSubRoute1!.contains(' - ') 
            ? _selectedSubRoute1!.split(' - ')[0] 
            : _selectedSubRoute1!;
      }
      
      if (_selectedSubRoute2 != null && _selectedSubRoute2!.isNotEmpty) {
        subRoute2Code = _selectedSubRoute2!.contains(' - ') 
            ? _selectedSubRoute2!.split(' - ')[0] 
            : _selectedSubRoute2!;
      }
      
      if (_selectedSubRoute3 != null && _selectedSubRoute3!.isNotEmpty) {
        subRoute3Code = _selectedSubRoute3!.contains(' - ') 
            ? _selectedSubRoute3!.split(' - ')[0] 
            : _selectedSubRoute3!;
      }

      // สร้าง list ของเส้นทางทั้งหมด
      List<String> allRoutes = [_selectedMainRoute!];
      List<String> allRouteCodes = [mainRouteCode];
      
      // เพิ่มเส้นทางรองที่เลือกไว้
      if (_selectedSubRoute1 != null && _selectedSubRoute1!.isNotEmpty) {
        allRoutes.add(_selectedSubRoute1!);
        allRouteCodes.add(subRoute1Code!);
      }
      
      if (_selectedSubRoute2 != null && _selectedSubRoute2!.isNotEmpty) {
        allRoutes.add(_selectedSubRoute2!);
        allRouteCodes.add(subRoute2Code!);
      }
      
      if (_selectedSubRoute3 != null && _selectedSubRoute3!.isNotEmpty) {
        allRoutes.add(_selectedSubRoute3!);
        allRouteCodes.add(subRoute3Code!);
      }

      // บันทึกข้อมูลการเลือกรถและเส้นทาง (รวมเส้นทางรอง)
      await _selectionService.saveSelection(
        userId: widget.member.id,
        vehicleId: _selectedVehicle!,
        routeName: _selectedMainRoute!, // เก็บชื่อเต็มสำหรับแสดงผล
        routeCode: mainRouteCode, // เก็บ route code สำหรับ API
        subRoute1: _selectedSubRoute1,
        subRoute1Code: subRoute1Code,
        subRoute2: _selectedSubRoute2,
        subRoute2Code: subRoute2Code,
        subRoute3: _selectedSubRoute3,
        subRoute3Code: subRoute3Code,
      );

      print(
        'VehicleSelectionScreen: Proceeding with vehicle: $_selectedVehicle',
      );
      print('Main route: $_selectedMainRoute, code: $mainRouteCode');
      if (subRoute1Code != null) print('Sub route 1: $_selectedSubRoute1, code: $subRoute1Code');
      if (subRoute2Code != null) print('Sub route 2: $_selectedSubRoute2, code: $subRoute2Code');
      if (subRoute3Code != null) print('Sub route 3: $_selectedSubRoute3, code: $subRoute3Code');
      print('All routes: ${allRoutes.join(", ")}');
      print('All route codes: ${allRouteCodes.join(", ")}');

      await Future.delayed(
        const Duration(milliseconds: 100),
      ); // การประมวลผลขั้นต่ำ

      if (mounted) {
        if (widget.forceSelection) {
          // ถ้าเป็นการเปลี่ยนการเลือก ให้กลับไปหน้าเดิม
          Navigator.pop(context);
        } else {
          // ถ้าเป็นการเลือกครั้งแรก ให้ไปหน้าหลัก
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => MainScreen(member: widget.member),
            ),
          );
        }
      }
    } catch (e) {
      print('VehicleSelectionScreen: Error proceeding: $e');
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            widget.forceSelection ? 'เปลี่ยนรถและเส้นทาง' : 'เลือกรถและเส้นทาง',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
          automaticallyImplyLeading: widget
              .forceSelection, // แสดงปุ่มย้อนกลับเมื่อ forceSelection = true
          leading: widget.forceSelection
              ? IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                )
              : null,
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                      // Welcome message
                      Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'สวัสดี ${widget.member.id}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            (_selectedVehicle != null || _selectedMainRoute != null)
                                ? 'ข้อมูลจากการเลือกครั้งก่อน: ${_selectedVehicle != null ? "รถ $_selectedVehicle" : ""} ${_selectedMainRoute != null ? "เส้นทางหลัก $_selectedMainRoute" : ""}'
                                : 'กรุณาเลือกรถและเส้นทางที่จะใช้งานวันนี้',
                            style: TextStyle(
                              color:
                                  (_selectedVehicle != null ||
                                      _selectedMainRoute != null)
                                  ? Colors.green.shade200
                                  : Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Vehicle Selection
                    const Text(
                      'เลือกทะเบียนรถ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GlassComboBox(
                      key: ValueKey('vehicle_$_formKey'), // ✅ เพิ่ม key
                      label: 'ทะเบียนรถ',
                      hintText: 'เลือกทะเบียนรถที่ต้องการใช้งาน',
                      value: _selectedVehicle,
                      items: _availableVehicles,
                      prefixIcon: Icons.directions_car,
                      onChanged: (value) {
                        setState(() {
                          _selectedVehicle = value;
                        });
                        print(
                          'VehicleSelectionScreen: Selected vehicle: $value',
                        );
                      },
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'กรุณาเลือกทะเบียนรถ';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    // Multiple Routes Selection
                    const Text(
                      'เลือกสายขนส่ง',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    // Container for multiple route selection
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.2),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          // Main Route (Required)
                          Row(
                            children: [
                              Expanded(
                                child: GlassComboBox(
                                  key: ValueKey('main_route_$_formKey'), // ✅ เพิ่ม key
                                  label: 'เส้นทางหลัก',
                                  hintText: 'เลือกเส้นทางหลัก (จำเป็น)',
                                  value: _selectedMainRoute,
                                  items: _availableRoutes,
                                  prefixIcon: Icons.route,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedMainRoute = value;
                                    });
                                    print('VehicleSelectionScreen: Selected main route: $value');
                                  },
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'กรุณาเลือกเส้นทางหลัก';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.blue.withOpacity(0.5),
                                  ),
                                ),
                                child: const Text(
                                  'หลัก',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Sub Route 1 (Optional)
                          Row(
                            children: [
                              Expanded(
                                child: GlassComboBox(
                                  key: ValueKey('sub_route_1_$_formKey'), // ✅ เพิ่ม key
                                  label: 'เส้นทางรอง 1',
                                  hintText: 'เลือกเส้นทางรอง (ไม่บังคับ)',
                                  value: _selectedSubRoute1,
                                  items: _availableRoutes,
                                  prefixIcon: Icons.alt_route,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedSubRoute1 = value;
                                    });
                                    print('VehicleSelectionScreen: Selected sub route 1: $value');
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.orange.withOpacity(0.5),
                                  ),
                                ),
                                child: const Text(
                                  'รอง',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Sub Route 2 (Optional)
                          Row(
                            children: [
                              Expanded(
                                child: GlassComboBox(
                                  key: ValueKey('sub_route_2_$_formKey'), // ✅ เพิ่ม key
                                  label: 'เส้นทางรอง 2',
                                  hintText: 'เลือกเส้นทางรอง (ไม่บังคับ)',
                                  value: _selectedSubRoute2,
                                  items: _availableRoutes,
                                  prefixIcon: Icons.alt_route,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedSubRoute2 = value;
                                    });
                                    print('VehicleSelectionScreen: Selected sub route 2: $value');
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.orange.withOpacity(0.5),
                                  ),
                                ),
                                child: const Text(
                                  'รอง',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Sub Route 3 (Optional)
                          Row(
                            children: [
                              Expanded(
                                child: GlassComboBox(
                                  key: ValueKey('sub_route_3_$_formKey'), // ✅ เพิ่ม key
                                  label: 'เส้นทางรอง 3',
                                  hintText: 'เลือกเส้นทางรอง (ไม่บังคับ)',
                                  value: _selectedSubRoute3,
                                  items: _availableRoutes,
                                  prefixIcon: Icons.alt_route,
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedSubRoute3 = value;
                                    });
                                    print('VehicleSelectionScreen: Selected sub route 3: $value');
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.orange.withOpacity(0.5),
                                  ),
                                ),
                                child: const Text(
                                  'รอง',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Show refresh button if no routes available
                    if (_availableRoutes.isNotEmpty &&
                        (_availableRoutes.first.contains(
                              'ไม่พบข้อมูลเส้นทาง',
                            ) ||
                            _availableRoutes.first.contains('เกิดข้อผิดพลาด')))
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.orange.withOpacity(0.3),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Colors.orange,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'ยังไม่มีข้อมูลเส้นทาง กรุณาไปที่หน้าจัดการเส้นทางเพื่อซิงค์ข้อมูล',
                                      style: TextStyle(
                                        color: Colors.orange,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: _loadData,
                                icon: Icon(Icons.refresh, size: 16),
                                label: Text('รีเฟรชข้อมูล'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    const SizedBox(height: 32),

                    // Clear Selection Button (only show if there are saved selections)
                    if (_selectedVehicle != null || _selectedMainRoute != null || 
                        _selectedSubRoute1 != null || _selectedSubRoute2 != null || _selectedSubRoute3 != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                // ล้างข้อมูลจาก SharedPreferences ก่อน
                                await _selectionService.clearSelection(
                                  widget.member.id,
                                );
                                
                                // ✅ ล้าง state variables ทั้งหมด + บังคับ rebuild
                                if (mounted) {
                                  setState(() {
                                    _selectedVehicle = null;
                                    _selectedMainRoute = null;
                                    _selectedSubRoute1 = null;
                                    _selectedSubRoute2 = null;
                                    _selectedSubRoute3 = null;
                                    _formKey = UniqueKey(); // ✅ บังคับให้ rebuild form ทั้งหมด
                                  });
                                  
                                  // ✅ รอให้ UI อัปเดตก่อนแสดง SnackBar
                                  await Future.delayed(const Duration(milliseconds: 100));
                                  
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('✅ ล้างข้อมูลการเลือกทั้งหมดแล้ว'),
                                        backgroundColor: Colors.green,
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                }
                              } catch (e) {
                                print('❌ Error clearing selection: $e');
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('❌ เกิดข้อผิดพลาด: $e'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(
                              Icons.clear_all,
                              color: Colors.white70,
                            ),
                            label: const Text(
                              'ล้างการเลือก',
                              style: TextStyle(color: Colors.white70),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: Colors.white.withOpacity(0.3),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Continue Button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors:
                                _selectedVehicle != null &&
                                    _selectedMainRoute != null
                                ? [Colors.blue.shade600, Colors.blue.shade800]
                                : [Colors.grey.shade600, Colors.grey.shade800],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed:
                              (_selectedVehicle != null &&
                                  _selectedMainRoute != null &&
                                  !_isSubmitting)
                              ? _proceedToMainScreen
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'เริ่มงาน',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
