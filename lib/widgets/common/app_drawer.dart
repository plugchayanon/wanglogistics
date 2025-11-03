import 'package:flutter/material.dart';
import '../../models/member.dart';
import '../../models/vehicle.dart';
import '../../models/transport_route.dart';
import '../../screens/vehicle/vehicle_list_screen.dart';
import '../../screens/vehicle/vehicle_selection_screen.dart';
import '../../screens/fuel/fuel_record_screen.dart';
import '../../screens/fuel/fuel_report_screen.dart';
import '../../screens/route/route_management.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/vehicle_delivery/vehicle_delivery_screen.dart';
import '../../screens/vehicle_schedule/vehicle_schedule_screen.dart';
import '../../screens/vehicle_schedule/vehicle_schedule_report_screen.dart';
import '../../services/auth_state_service.dart';
import '../../services/vehicle_selection_service.dart';
import '../../services/vehicle_service.dart';
import 'glass_widgets.dart';

class AppDrawer extends StatefulWidget {
  final Member member;

  const AppDrawer({super.key, required this.member});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  final VehicleService _vehicleService = VehicleService();
  Vehicle? _selectedVehicle;
  TransportRoute? _selectedRoute;
  bool _isLoadingSelection = true;

  @override
  void initState() {
    super.initState();
    if (widget.member.role == UserRole.user) {
      _loadUserSelections();
    } else {
      _isLoadingSelection = false;
    }
  }

  Future<void> _loadUserSelections() async {
    try {
      // ดึงรถที่เลือกไว้แล้วจาก VehicleSelectionService
      final vehicleId = await _selectionService.getSelectedVehicle(
        widget.member.id,
      );
      final routeName = await _selectionService.getSelectedRoute(
        widget.member.id,
      );

      if (mounted) {
        setState(() {
          // ดึงข้อมูลรถจริงจาก VehicleService หาก vehicleId มีค่า
          if (vehicleId != null && vehicleId.isNotEmpty) {
            _loadVehicleData(vehicleId);
          }

          // สร้าง TransportRoute object ชั่วคราวเพื่อแสดงผล
          if (routeName != null) {
            _selectedRoute = TransportRoute(
              id: 'temp',
              routeName: routeName,
              startLocation: '',
              endLocation: '',
              distance: 0,
              estimatedDuration: 0,
              description: '',
            );
          }

          _isLoadingSelection = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingSelection = false;
        });
      }
    }
  }

  Future<void> _loadVehicleData(String vehicleId) async {
    try {
      // ดึงข้อมูลรถจริงจาก VehicleService โดยใช้ license number
      final vehicle = await _vehicleService.getVehicleByLicense(vehicleId);
      
      if (mounted && vehicle != null) {
        setState(() {
          _selectedVehicle = vehicle;
        });
      }
    } catch (e) {
      print('Error loading vehicle data: $e');
      // หากเกิดข้อผิดพลาด ให้เก็บค่าเป็น null
      if (mounted) {
        setState(() {
          _selectedVehicle = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.transparent,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                child: GlassContainer(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: Colors.white.withOpacity(0.2),
                        child: Icon(
                          Icons.person,
                          size: 35,
                          color: Colors.white.withOpacity(0.8),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'ผู้ใช้: ${widget.member.id}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),

                      // แสดงข้อมูลทะเบียนรถและเส้นทางสำหรับ user
                      if (widget.member.role == UserRole.user &&
                          !_isLoadingSelection) ...[
                        const SizedBox(height: 8),
                        _buildUserSelectionInfo(),
                        const SizedBox(height: 8),
                        _buildChangeSelectionButtons(context),
                      ] else if (widget.member.role == UserRole.user &&
                          _isLoadingSelection) ...[
                        const SizedBox(height: 8),
                        const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                          strokeWidth: 2,
                        ),
                      ],

                      if (widget.member.role == UserRole.admin) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.8),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Admin',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Menu Items
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildDrawerItem(
                      context,
                      icon: Icons.home,
                      title: 'หน้าหลัก',
                      onTap: () {
                        Navigator.popUntil(context, (route) => route.isFirst);
                      },
                    ),

                    _buildDrawerItem(
                      context,
                      icon: Icons.directions_car,
                      title: 'ข้อมูลทะเบียนรถ',
                      onTap: () {
                        Navigator.pop(context); // ปิด drawer
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                VehicleListScreen(member: widget.member),
                          ),
                        );
                      },
                    ),

                    // เมนูเข้าออกงาน - เฉพาะ User (Member) เท่านั้น
                    if (widget.member.role == UserRole.user) ...[
                      _buildDrawerItem(
                        context,
                        icon: Icons.local_gas_station,
                        title: 'ระยะทางและน้ำมัน',
                        onTap: () {
                          Navigator.pop(context); // ปิด drawer
                          _navigateToFuelRecord(context, widget.member);
                        },
                      ),
                      
                      // เมนูระบบรับ-ส่งรถ - แสดงเฉพาะเมื่อเลือกรถร่วมวังเภสัช
                      if (_canAccessVehicleDelivery()) ...
                        _buildVehicleDeliveryMenuItem(context),
                        
                      // เมนูตารางการเดินรถ - แสดงสำหรับ User ที่เลือกรถแล้ว
                      if (_selectedVehicle != null) ...
                        _buildVehicleScheduleMenuItem(context),
                    ],

                    if (widget.member.role == UserRole.admin) ...[
                      // เมนูตารางการเดินรถ - สำหรับ Admin
                      ..._buildVehicleScheduleMenuItem(context),
                      
                      _buildDrawerItem(
                        context,
                        icon: Icons.analytics,
                        title: 'รายงานการใช้น้ำมัน',
                        onTap: () {
                          Navigator.pop(context); // ปิด drawer
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  FuelReportScreen(member: widget.member),
                            ),
                          );
                        },
                      ),
                      
                      _buildDrawerItem(
                        context,
                        icon: Icons.event_note,
                        title: 'รายงานตารางเดินรถ',
                        onTap: () {
                          Navigator.pop(context); // ปิด drawer
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  VehicleScheduleReportScreen(member: widget.member),
                            ),
                          );
                        },
                      ),
                    ],

                    const Divider(color: Colors.white24, thickness: 1),

                    // Admin only - Route Management
                    if (widget.member.role == UserRole.admin) ...[
                      const SizedBox(height: 8),
                      _buildDrawerItem(
                        context,
                        icon: Icons.route,
                        title: 'จัดการเส้นทาง',
                        onTap: () {
                          Navigator.pop(context); // ปิด drawer
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  RouteManagementScreen(member: widget.member),
                            ),
                          );
                        },
                      ),
                      const Divider(color: Colors.white24, thickness: 1),
                    ],

                    const SizedBox(height: 8),

                    _buildDrawerItem(
                      context,
                      icon: Icons.logout,
                      title: 'ออกจากระบบ',
                      color: Colors.red.withOpacity(0.8),
                      onTap: () {
                        _showLogoutDialog(context);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? color,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                color: color ?? Colors.white.withOpacity(0.8),
                size: 24,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: color ?? Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Colors.white.withOpacity(0.4),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF203A43),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: const Text(
            'ออกจากระบบ',
            style: TextStyle(color: Colors.white),
          ),
          content: const Text(
            'คุณต้องการออกจากระบบหรือไม่?',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'ยกเลิก',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context); // ปิด dialog

                // ล็อกเอาท์และล้างข้อมูล
                final authService = AuthStateService();
                await authService.logout();

                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (context) => const LoginScreen(),
                    ),
                    (route) => false, // ล้าง stack ทั้งหมด
                  );
                }
              },
              child: const Text(
                'ออกจากระบบ',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  // Widget แสดงข้อมูลทะเบียนรถและเส้นทางของ user
  Widget _buildUserSelectionInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ข้อมูลทะเบียนรถ
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions_car, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Text(
                'รถ: ${_selectedVehicle?.licenseNumber ?? 'ไม่ได้เลือก'}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // ข้อมูลเส้นทาง
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.route, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'เส้นทาง: ${_selectedRoute?.routeName ?? 'ไม่ได้เลือก'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Widget ปุ่มสำหรับเปลี่ยนทะเบียนรถและเส้นทาง
  Widget _buildChangeSelectionButtons(BuildContext context) {
    return GestureDetector(
      onTap: () => _showChangeSelectionDialog(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.3),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange.withOpacity(0.5), width: 1),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.edit, color: Colors.white, size: 14),
            SizedBox(width: 6),
            Text(
              'เปลี่ยนรถและเส้นทาง',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Dialog เปลี่ยนรถและเส้นทาง
  void _showChangeSelectionDialog(BuildContext context) {
    Navigator.pop(context); // ปิด drawer
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VehicleSelectionScreen(
          member: widget.member,
          forceSelection: true, // บังคับให้เลือกใหม่
        ),
      ),
    ).then((_) {
      // Refresh ข้อมูลหลังจากกลับมา
      _loadUserSelections();
    });
  }

  // ฟังก์ชันสำหรับไปยังหน้าบันทึกน้ำมัน
  Future<void> _navigateToFuelRecord(
    BuildContext context,
    Member member,
  ) async {
    final selectionService = VehicleSelectionService();

    try {
      // ตรวจสอบว่ามีการเลือกรถแล้วหรือไม่
      final hasSelection = await selectionService.hasSelection(member.id);

      if (hasSelection) {
        // ดึงข้อมูลรถที่เลือก
        final selectedVehicle = await selectionService.getSelectedVehicle(
          member.id,
        );

        if (selectedVehicle != null && context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => FuelRecordScreen(
                member: member,
                selectedVehicle: selectedVehicle,
              ),
            ),
          );
        } else {
          // หากไม่มีข้อมูลรถที่เลือก ให้ไปหน้าเลือกรถก่อน
          if (context.mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => VehicleSelectionScreen(member: member),
              ),
            );
          }
        }
      } else {
        // หากไม่เคยเลือกรถ ให้ไปหน้าเลือกรถก่อน
        if (context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VehicleSelectionScreen(member: member),
            ),
          );
        }
      }
    } catch (e) {
      print('AppDrawer: Error navigating to fuel record: $e');

      // หากเกิดข้อผิดพลาด ให้ไปหน้าเลือกรถเพื่อความปลอดภัย
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VehicleSelectionScreen(member: member),
          ),
        );
      }
    }
  }

  // ตรวจสอบว่าสามารถเข้าถึงระบบรับ-ส่งรถได้หรือไม่
  bool _canAccessVehicleDelivery() {
    // ต้องเป็น user และมีรถที่เลือกแล้วและเป็นรถร่วมวังเภสัช
    return widget.member.role == UserRole.user &&
           _selectedVehicle != null &&
           _selectedVehicle!.vehicleType == 'รถร่วมวังเภสัช';
  }

  // สร้างเมนูระบบรับ-ส่งรถ
  List<Widget> _buildVehicleDeliveryMenuItem(BuildContext context) {
    return [
      _buildDrawerItem(
        context,
        icon: Icons.local_shipping,
        title: 'เริ่มงาน-ส่งงาน',
        onTap: () {
          Navigator.pop(context); // ปิด drawer
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VehicleDeliveryScreen(member: widget.member),
            ),
          );
        },
      ),
    ];
  }

  // สร้างเมนูตารางการเดินรถ
  List<Widget> _buildVehicleScheduleMenuItem(BuildContext context) {
    String title = 'ตารางการเดินรถ';
    
    if (widget.member.role == UserRole.admin) {
      title = 'ตารางการเดินรถ (Admin)';
    } else if (_selectedVehicle != null) {
      title = 'ตารางการเดินรถ';
    }
    
    return [
      _buildDrawerItem(
        context,
        icon: Icons.schedule,
        title: title,
        onTap: () {
          Navigator.pop(context); // ปิด drawer
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => VehicleScheduleScreen(member: widget.member),
            ),
          );
        },
      ),
    ];
  }
}
