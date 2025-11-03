import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/member.dart';
import '../../models/fuel_consumption.dart';
import '../../services/fuel_consumption_service.dart';
import '../../services/location_service.dart';
import '../../widgets/common/app_drawer.dart';
import '../../widgets/common/glass_text_field.dart';
import '../user_main_screen.dart';

class FuelRecordScreen extends StatefulWidget {
  final Member member;
  final String selectedVehicle;

  const FuelRecordScreen({
    super.key,
    required this.member,
    required this.selectedVehicle,
  });

  @override
  State<FuelRecordScreen> createState() => _FuelRecordScreenState();
}

class _FuelRecordScreenState extends State<FuelRecordScreen> {
  final _formKey = GlobalKey<FormState>();
  final FuelConsumptionService _fuelService = FuelConsumptionService();
  final ImagePicker _picker = ImagePicker();

  // Controllers
  final TextEditingController _mileageController = TextEditingController();
  final TextEditingController _fuelAmountController = TextEditingController();
  final TextEditingController _fuelPriceController = TextEditingController();
  final TextEditingController _totalCostController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  // Images
  File? _pumpNumberImage;
  File? _receiptImage;
  File? _mileageImage;
  File? _carImage;

  // State
  bool _isLoading = false;
  bool _isSubmitting = false;
  FuelConsumption? _lastRecord;

  // GPS Location
  LocationData? _currentLocation;
  bool _isGettingLocation = false;

  @override
  void initState() {
    super.initState();
    _loadLastRecord();
  }

  @override
  void dispose() {
    _mileageController.dispose();
    _fuelAmountController.dispose();
    _fuelPriceController.dispose();
    _totalCostController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadLastRecord() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final lastRecord = await _fuelService.getLatestFuelConsumption(
        widget.selectedVehicle,
      );
      if (mounted) {
        setState(() {
          _lastRecord = lastRecord;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('FuelRecordScreen: Error loading last record: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Check GPS and get current location - Required before submitting
  Future<Position?> _getCurrentLocationRequired() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณาเปิด GPS ก่อนทำการบันทึกข้อมูล'),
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
              content: Text('❌ กรุณาอนุญาตการเข้าถึงตำแหน่งก่อนทำการบันทึกข้อมูล'),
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

  Future<void> _pickImage(ImageSource source, String imageType) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          switch (imageType) {
            case 'pump':
              _pumpNumberImage = File(image.path);
              break;
            case 'receipt':
              _receiptImage = File(image.path);
              break;
            case 'mileage':
              _mileageImage = File(image.path);
              break;
            case 'car':
              _carImage = File(image.path);
              break;
          }
        });
        print('FuelRecordScreen: Image selected: ${image.path}');
      }
    } catch (e) {
      print('FuelRecordScreen: Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการเลือกรูปภาพ: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showImageSourceDialog(String imageType) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF203A43),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.white),
              title: const Text(
                'ถ่ายรูป',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera, imageType);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.white),
              title: const Text(
                'เลือกจากแกลเลอรี่',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery, imageType);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _submitRecord() async {
    if (!_formKey.currentState!.validate()) return;

    // ตรวจสอบรูปภาพที่จำเป็น (ยกเว้นรูปใบเสร็จ)
    if (_pumpNumberImage == null || _mileageImage == null || _carImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณาแนบรูปภาพ: หมายเลขปั๊ม, ไมล์รถ, และรูปรถ'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // ตรวจสอบว่าเลขไมค์ไม่น้อยกว่าครั้งก่อน
    final double currentMileage = double.parse(_mileageController.text);
    if (_lastRecord != null && currentMileage <= _lastRecord!.mileageReading) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'เลขไมค์ต้องมากกว่าครั้งที่แล้ว (${_lastRecord!.mileageReading} กม.)',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _isGettingLocation = true;
    });

    try {
      // ตรวจสอบ GPS ก่อนทำการบันทึก (บังคับ)
      print('FuelRecordScreen: Checking GPS location...');
      final Position? gpsPosition = await _getCurrentLocationRequired();
      
      if (gpsPosition == null) {
        // GPS ไม่พร้อมใช้งาน - หยุดการบันทึก
        setState(() {
          _isSubmitting = false;
          _isGettingLocation = false;
        });
        return;
      }

      print('FuelRecordScreen: GPS location confirmed: ${gpsPosition.latitude}, ${gpsPosition.longitude}');

      final String recordId = DateTime.now().millisecondsSinceEpoch.toString();

      // รับข้อมูลที่อยู่จาก GPS
      try {
        _currentLocation = await LocationService.getCurrentLocationWithAddress();
        setState(() {
          _isGettingLocation = false;
        });
      } catch (e) {
        print('FuelRecordScreen: Could not get address, using GPS coordinates only');
        setState(() {
          _isGettingLocation = false;
        });
      }

      // อัปโหลดรูปภาพ
      print('FuelRecordScreen: Uploading images...');
      final String pumpNumberImageUrl = await _fuelService.uploadImage(
        _pumpNumberImage!,
        widget.selectedVehicle,
        'pump_number',
        recordId,
      );

      // อัปโหลดรูปใบเสร็จเฉพาะที่มี
      String? receiptImageUrl;
      if (_receiptImage != null) {
        receiptImageUrl = await _fuelService.uploadImage(
          _receiptImage!,
          widget.selectedVehicle,
          'receipt',
          recordId,
        );
      }

      final String mileageImageUrl = await _fuelService.uploadImage(
        _mileageImage!,
        widget.selectedVehicle,
        'mileage',
        recordId,
      );

      final String carImageUrl = await _fuelService.uploadImage(
        _carImage!,
        widget.selectedVehicle,
        'car',
        recordId,
      );

      // สร้างข้อมูลการเติมน้ำมัน
      final fuelConsumption = FuelConsumption(
        id: recordId,
        vehicleLicense: widget.selectedVehicle,
        userId: widget.member.id,
        mileageReading: currentMileage,
        mileageImageUrl: mileageImageUrl,
        fuelAmount: double.parse(_fuelAmountController.text),
        fuelPrice: double.parse(_fuelPriceController.text),
        totalCost: double.parse(_totalCostController.text),
        pumpNumberImageUrl: pumpNumberImageUrl,
        receiptImageUrl: receiptImageUrl, // null หากไม่มีรูป
        carImageUrl: carImageUrl,
        recordedAt: DateTime.now(),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        // เพิ่มข้อมูล GPS (บังคับมี)
        latitude: gpsPosition.latitude,
        longitude: gpsPosition.longitude,
        locationAddress: _currentLocation?.address,
      );

      // บันทึกข้อมูล
      await _fuelService.addFuelConsumption(fuelConsumption);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('บันทึกข้อมูลการเติมน้ำมันสำเร็จ'),
            backgroundColor: Colors.green,
          ),
        );

        // กลับไปหน้าหลัก
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MainScreen(member: widget.member),
          ),
        );
      }
    } catch (e) {
      print('FuelRecordScreen: Error submitting record: $e');
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isGettingLocation = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการบันทึกข้อมูล: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildImagePickerCard({
    required String title,
    required String description,
    required File? selectedImage,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      height: 120,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: selectedImage != null
              ? Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image.file(
                        selectedImage,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.green.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.add_a_photo,
                      color: Colors.white54,
                      size: 32,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
        ),
      ),
    );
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
        drawer: AppDrawer(member: widget.member),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'บันทึกการเติมน้ำมัน',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => MainScreen(member: widget.member),
                ),
              );
            },
          ),
        ),
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Vehicle Info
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
                            const Text(
                              'ทะเบียนรถ',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.selectedVehicle,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (_lastRecord != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                'เลขไมค์ครั้งล่าสุด: ${_lastRecord!.mileageReading} กม.',
                                style: const TextStyle(
                                  color: Colors.blue,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Mileage Input
                      const Text(
                        'เลขไมล์ขณะเติมน้ำมัน (กิโลเมตร)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GlassTextField(
                        label: 'เลขไมล์',
                        controller: _mileageController,
                        prefixIcon: Icons.speed,
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'กรุณากรอกเลขไมล์';
                          }
                          final double? mileage = double.tryParse(value);
                          if (mileage == null || mileage <= 0) {
                            return 'กรุณากรอกเลขไมล์ที่ถูกต้อง';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Fuel Amount Input
                      const Text(
                        'จำนวนน้ำมันที่เติม (ลิตร)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GlassTextField(
                        label: 'จำนวนลิตร',
                        controller: _fuelAmountController,
                        prefixIcon: Icons.local_gas_station,
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'กรุณากรอกจำนวนน้ำมัน';
                          }
                          final double? amount = double.tryParse(value);
                          if (amount == null || amount <= 0) {
                            return 'กรุณากรอกจำนวนน้ำมันที่ถูกต้อง';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Fuel Price Input
                      const Text(
                        'ราคาน้ำมัน (บาทต่อลิตร)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GlassTextField(
                        label: 'ราคาต่อลิตร',
                        controller: _fuelPriceController,
                        prefixIcon: Icons.attach_money,
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'กรุณากรอกราคาน้ำมัน';
                          }
                          final double? price = double.tryParse(value);
                          if (price == null || price <= 0) {
                            return 'กรุณากรอกราคาน้ำมันที่ถูกต้อง';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Total Cost Input
                      const Text(
                        'ค่าน้ำมันรวม (บาท)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GlassTextField(
                        label: 'ค่าน้ำมันรวม',
                        controller: _totalCostController,
                        prefixIcon: Icons.receipt,
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'กรุณากรอกค่าน้ำมันรวม';
                          }
                          final double? cost = double.tryParse(value);
                          if (cost == null || cost <= 0) {
                            return 'กรุณากรอกค่าน้ำมันรวมที่ถูกต้อง';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),

                      // Images Section
                      const Text(
                        'รูปภาพประกอบ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Image Grid - 2x2
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                const Text(
                                  'เลขที่ตู้จ่ายน้ํามัน',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _buildImagePickerCard(
                                  title: 'เลขที่ตู้จ่ายน้ํามัน',
                                  description: 'ถ่ายรูปเลขตู้จ่ายน้ํามัน',
                                  selectedImage: _pumpNumberImage,
                                  onTap: () => _showImageSourceDialog('pump'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              children: [
                                const Text(
                                  'บิล/ใบเสร็จ (ถ้ามี)',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _buildImagePickerCard(
                                  title: 'บิล/ใบเสร็จ',
                                  description: 'มีก็ได้ไม่มีก็ได้',
                                  selectedImage: _receiptImage,
                                  onTap: () => _showImageSourceDialog('receipt'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                const Text(
                                  'รูปภาพเรือนไมล์รถ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _buildImagePickerCard(
                                  title: 'รูปภาพเรือนไมล์รถ',
                                  description: 'ถ่ายรูปเรือนไมล์',
                                  selectedImage: _mileageImage,
                                  onTap: () => _showImageSourceDialog('mileage'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              children: [
                                const Text(
                                  'รูปภาพรถ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _buildImagePickerCard(
                                  title: 'รูปภาพรถ',
                                  description: 'ถ่ายรูปภาพรถ',
                                  selectedImage: _carImage,
                                  onTap: () => _showImageSourceDialog('car'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Notes Section
                      const Text(
                        'หมายเหตุ (ถ้ามี)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GlassTextField(
                        label: 'หมายเหตุเพิ่มเติม',
                        controller: _notesController,
                        prefixIcon: Icons.note_alt,
                        maxLines: 3,
                      ),

                      const SizedBox(height: 24),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.blue.shade600,
                                Colors.blue.shade800,
                              ],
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
                            onPressed: _isSubmitting ? null : _submitRecord,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: _isSubmitting
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                            Colors.white,
                                          ),
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        _isGettingLocation ? 'กำลังรับ GPS...' : 'กำลังบันทึก...',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  )
                                : const Text(
                                    'บันทึกข้อมูล',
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
      ),
    );
  }

}
