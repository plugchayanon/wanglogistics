import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/member.dart';
import '../../models/vehicle.dart';
import '../../models/vehicle_delivery.dart';
import '../../services/vehicle_delivery_service.dart';
import '../../services/vehicle_service.dart';
import '../../services/vehicle_selection_service.dart';
import '../../widgets/vehicle_delivery/vehicle_delivery_widgets.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../widgets/common/app_drawer.dart';

class VehicleDeliveryScreen extends StatefulWidget {
  final Member member;

  const VehicleDeliveryScreen({super.key, required this.member});

  @override
  State<VehicleDeliveryScreen> createState() => _VehicleDeliveryScreenState();
}

class _VehicleDeliveryScreenState extends State<VehicleDeliveryScreen> {
  final VehicleDeliveryService _deliveryService = VehicleDeliveryService();
  final VehicleService _vehicleService = VehicleService();
  final VehicleSelectionService _selectionService = VehicleSelectionService();
  final ImagePicker _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();
  final _mileageController = TextEditingController();

  bool _isLoading = false;
  Vehicle? _selectedVehicle;
  File? _selectedImage;
  Map<String, VehicleDelivery?> _todayDelivery = {
    'pickup': null,
    'return': null,
  };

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
    if (_canAccessDelivery()) {
      _loadInitialData();
    }
  }

  @override
  void dispose() {
    _mileageController.dispose();
    super.dispose();
  }

  // ตรวจสอบว่า member มี role ที่สามารถเข้าถึงระบบรับ-ส่งรถได้หรือไม่
  bool _canAccessDelivery() {
    // อนุญาตเฉพาะ role 'user' (ซึ่งเป็น member) เท่านั้น
    return widget.member.role == UserRole.user;
  }

  Future<void> _loadInitialData() async {
    await _loadSelectedVehicle();
  }

  Future<void> _loadSelectedVehicle() async {
    try {
      setState(() {
        _isLoading = true;
      });

      // ดึงรถที่เลือกไว้แล้วจาก VehicleSelectionService
      final selectedVehicleId = await _selectionService.getSelectedVehicle(
        widget.member.id,
      );
      print('Selected vehicle ID from service: $selectedVehicleId');

      if (selectedVehicleId != null && selectedVehicleId.isNotEmpty) {
        // ดึงข้อมูลรถจาก VehicleService โดยใช้ license number
        final vehicle = await _vehicleService.getVehicleByLicense(
          selectedVehicleId,
        );
        print(
          'Vehicle found: ${vehicle?.licenseNumber}, type: ${vehicle?.vehicleType}, active: ${vehicle?.isActive}',
        );

        if (vehicle != null &&
            vehicle.vehicleType == 'รถร่วมวังเภสัช' &&
            vehicle.isActive) {
          if (mounted) {
            setState(() {
              _selectedVehicle = vehicle;
              _isLoading = false;
            });
            await _loadTodayDeliveryData();
          }
        } else {
          // รถที่เลือกไม่ใช่รถร่วมวังเภสัชหรือไม่ active ให้โหลดรถที่มีจาก service
          await _loadAvailableVehicles();
        }
      } else {
        // ยังไม่ได้เลือกรถ ให้โหลดรถที่มีจาก service
        await _loadAvailableVehicles();
      }
    } catch (e) {
      print('Error loading selected vehicle: $e');
      // หากเกิดข้อผิดพลาด ให้โหลดรถที่มีจาก service
      await _loadAvailableVehicles();
    }
  }

  Future<void> _loadAvailableVehicles() async {
    try {
      final vehicles = await _deliveryService.getAvailableVehicles();
      print('Available vehicles from delivery service: ${vehicles.length}');
      for (var v in vehicles) {
        print(
          'Vehicle: ${v.licenseNumber}, type: ${v.vehicleType}, active: ${v.isActive}',
        );
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
          // เลือกรถแรกเป็นค่าเริ่มต้น (ถ้ามี)
          if (vehicles.isNotEmpty && _selectedVehicle == null) {
            _selectedVehicle = vehicles.first;
            _loadTodayDeliveryData();
          }
        });
      }
    } catch (e) {
      print('Error loading available vehicles: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถโหลดข้อมูลรถได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadTodayDeliveryData() async {
    if (_selectedVehicle == null) return;

    try {
      final todayData = await _deliveryService.getTodayDelivery(
        widget.member.id,
        _selectedVehicle!.licenseNumber,
      );

      if (mounted) {
        setState(() {
          _todayDelivery = todayData;
        });
      }
    } catch (e) {
      print('Error loading today delivery data: $e');
      // ไม่แสดง error message เพราะไม่สำคัญมาก
      if (mounted) {
        setState(() {
          _todayDelivery = {'pickup': null, 'return': null};
        });
      }
    }
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (photo != null) {
        setState(() {
          _selectedImage = File(photo.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถถ่ายรูปได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _selectedImage = null;
    });
  }

  Future<void> _recordDelivery(VehicleDeliveryType type) async {
    if (_selectedVehicle == null || !_formKey.currentState!.validate()) {
      return;
    }

    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    // แสดง loading dialog
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: Colors.transparent,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.orange),
              const SizedBox(height: 16),
              Text(
                'กำลังบันทึก${type.typeDisplayName}...',
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                'กรุณารอสักครู่',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      );
    }

    try {
      // Get GPS location with timeout
      final position = await _deliveryService.getCurrentLocation().timeout(
        const Duration(seconds: 30),
      );

      // Parse mileage
      final int mileage = int.parse(_mileageController.text);

      // Record delivery with timeout
      await _deliveryService
          .recordDelivery(
            member: widget.member,
            vehicle: _selectedVehicle!,
            type: type,
            mileage: mileage,
            position: position,
            image: _selectedImage,
            notes: null,
          )
          .timeout(const Duration(seconds: 30));

      // Reload today's delivery data
      await _loadTodayDeliveryData();

      // ปิด loading dialog
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      // Clear form
      _mileageController.clear();
      _selectedImage = null;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ บันทึก${type.typeDisplayName}สำเร็จ'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      // ปิด loading dialog
      if (mounted && Navigator.canPop(context)) {
        Navigator.of(context).pop();
      }

      String errorMessage = 'เกิดข้อผิดพลาด: $e';
      if (e.toString().contains('TimeoutException')) {
        errorMessage = 'หมดเวลาการทำงาน กรุณาตรวจสอบสัญญาณและลองใหม่';
      } else if (e.toString().contains('location')) {
        errorMessage = 'ไม่สามารถรับตำแหน่ง GPS ได้ กรุณาตรวจสอบการตั้งค่า GPS';
      } else if (e.toString().contains('permission')) {
        errorMessage = 'กรุณาอนุญาตการเข้าถึงตำแหน่งและลองใหม่';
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
              onPressed: () => _recordDelivery(type),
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

  bool _canPickup() {
    return _selectedVehicle != null && 
           _todayDelivery['pickup'] == null &&
           _mileageController.text.isNotEmpty &&
           _selectedImage != null;
  }

  bool _canReturn() {
    return _selectedVehicle != null &&
           _todayDelivery['pickup'] != null &&
           _todayDelivery['return'] == null &&
           _mileageController.text.isNotEmpty &&
           _selectedImage != null;
  }

  @override
  Widget build(BuildContext context) {
    // ตรวจสอบสิทธิ์การเข้าถึง
    if (!_canAccessDelivery()) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text(
            'เริ่มงาน-ส่งงาน',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        drawer: AppDrawer(member: widget.member),
        body: Container(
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
                        'ระบบรับ-ส่งรถสำหรับพนักงานเท่านั้น',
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
            'เริ่มงาน-ส่งงาน',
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
      ),
          drawer: AppDrawer(member: widget.member),
          body: SafeArea(
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  GlassContainer(
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_shipping,
                          size: 48,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ระบบเริ่มงาน-ส่งงาน',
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

                    // Today's Status
                    VehicleDeliveryStatusWidget(
                      pickup: _todayDelivery['pickup'],
                      returnVehicle: _todayDelivery['return'],
                    ),
                  ] else if (!_isLoading) ...[
                    // แสดงข้อความเมื่อไม่มีรถที่เหมาะสม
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
                            'ไม่พบรถร่วมวังเภสัช',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'กรุณาตรวจสอบการเลือกรถในหน้าหลัก\nหรือติดต่อผู้ดูแลระบบ',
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

                  const SizedBox(height: 24),

                  // Mileage Input
                  MileageInputWidget(
                    controller: _mileageController,
                    label: 'เลขไมล์รถ',
                  ),

                  const SizedBox(height: 24),

                  // Image Input
                  ImagePreviewWidget(
                    image: _selectedImage,
                    onTakePhoto: _takePhoto,
                    onRemovePhoto: _removePhoto,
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

                        // Pickup Button
                        VehicleDeliveryButton(
                          type: VehicleDeliveryType.pickup,
                          isEnabled: _canPickup(),
                          isLoading: _isLoading,
                          onPressed: () =>
                              _recordDelivery(VehicleDeliveryType.pickup),
                        ),

                        const SizedBox(height: 12),

                        // Return Button
                        VehicleDeliveryButton(
                          type: VehicleDeliveryType.returnVehicle,
                          isEnabled: _canReturn(),
                          isLoading: _isLoading,
                          onPressed: () => _recordDelivery(
                            VehicleDeliveryType.returnVehicle,
                          ),
                        ),
                      ],
                    ),
                  ),

                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
