import 'package:flutter/material.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../widgets/common/app_drawer.dart';
import '../../models/vehicle.dart';
import '../../models/member.dart';
import '../../services/vehicle_service.dart';
import 'vehicle_detail_screen.dart';
import 'vehicle_registration_screen.dart';

class VehicleListScreen extends StatefulWidget {
  final Member member;

  const VehicleListScreen({super.key, required this.member});

  @override
  State<VehicleListScreen> createState() => _VehicleListScreenState();
}

class _VehicleListScreenState extends State<VehicleListScreen> {
  final VehicleService _vehicleService = VehicleService();
  List<Vehicle> _vehicles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  Future<void> _loadVehicles() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final vehicles = await _vehicleService.getAllVehicles();
      
      if (mounted) {
        setState(() {
          _vehicles = vehicles;
          _isLoading = false;
        });
      }
    } catch (e) {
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

  Future<void> _refreshVehicles() async {
    await _loadVehicles();
  }

  Widget _buildVehicleCard(Vehicle vehicle) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 16),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VehicleDetailScreen(
              vehicle: vehicle,
              member: widget.member,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // License Plate Icon
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3),
                ),
              ),
              child: const Icon(
                Icons.directions_car,
                color: Colors.white,
                size: 30,
              ),
            ),
            
            const SizedBox(width: 16),
            
            // Vehicle Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vehicle.licenseNumber,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (vehicle.vehicleType != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.blue.withOpacity(0.5),
                        ),
                      ),
                      child: Text(
                        vehicle.vehicleType!,
                        style: const TextStyle(
                          color: Colors.lightBlueAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    'เพิ่มโดย: ID ${vehicle.createdBy}',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'วันที่เพิ่ม: ${_formatDate(vehicle.createdAt)}',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            
            // Status Icons
            Column(
              children: [
                if (vehicle.registrationImageUrl != null)
                  Container(
                    padding: const EdgeInsets.all(4),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.description,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                if (vehicle.compulsoryInsuranceImageUrl != null)
                  Container(
                    padding: const EdgeInsets.all(4),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: const BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.security,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                if (vehicle.carInsuranceImageUrl != null)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.orange,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shield,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
              ],
            ),
            
            const SizedBox(width: 8),
            
            // Arrow Icon
            Icon(
              Icons.chevron_right,
              color: Colors.white.withOpacity(0.5),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F2027),
            Color(0xFF203A43),
            Color(0xFF2C5364),
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        drawer: AppDrawer(member: widget.member),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'ข้อมูลทะเบียนรถ',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            // แสดงปุ่มเพิ่มรถเฉพาะ admin เท่านั้น
            if (widget.member.role == UserRole.admin) ...[
              IconButton(
                onPressed: () async {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => VehicleRegistrationScreen(
                        member: widget.member,
                      ),
                    ),
                  );
                  // รีเฟรชข้อมูลหากมีการเพิ่มรถใหม่
                  if (result == true) {
                    _refreshVehicles();
                  }
                },
                icon: const Icon(
                  Icons.add,
                  color: Colors.white,
                  size: 24,
                ),
                tooltip: 'เพิ่มรถใหม่ (เฉพาะผู้ดูแล)',
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: Colors.white,
                  ),
                )
              : _vehicles.isEmpty
                  ? Center(
                      child: GlassContainer(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.directions_car_outlined,
                              size: 64,
                              color: Colors.white.withOpacity(0.5),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'ยังไม่มีข้อมูลทะเบียนรถ',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'เพิ่มทะเบียนรถใหม่เพื่อเริ่มต้นใช้งาน',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.5),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _refreshVehicles,
                      color: Colors.white,
                      backgroundColor: const Color(0xFF203A43),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(24),
                        itemCount: _vehicles.length,
                        itemBuilder: (context, index) {
                          return _buildVehicleCard(_vehicles[index]);
                        },
                      ),
                    ),
        ),
      ),
    );
  }
}
