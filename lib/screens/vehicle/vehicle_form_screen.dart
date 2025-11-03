import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../widgets/common/app_drawer.dart';
import '../../models/vehicle.dart';
import '../../models/member.dart';
import '../../services/vehicle_service.dart';

class VehicleFormScreen extends StatefulWidget {
  final Member member;
  final Vehicle? existingVehicle; // null = สร้างใหม่, มีค่า = แก้ไข

  const VehicleFormScreen({
    super.key,
    required this.member,
    this.existingVehicle,
  });

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _licenseController = TextEditingController();
  final VehicleService _vehicleService = VehicleService();
  final ImagePicker _picker = ImagePicker();

  File? _registrationImage;
  File? _compulsoryInsuranceImage;
  File? _carInsuranceImage;

  bool _isLoading = false;
  bool _isUpdate = false;
  List<String> _existingLicenses = [];
  String? _selectedLicense;

  @override
  void initState() {
    super.initState();
    _isUpdate = widget.existingVehicle != null;
    _initializeForm();
    _loadExistingLicenses();
  }

  void _initializeForm() {
    if (_isUpdate && widget.existingVehicle != null) {
      _licenseController.text = widget.existingVehicle!.licenseNumber;
      _selectedLicense = widget.existingVehicle!.licenseNumber;
    }
  }

  Future<void> _loadExistingLicenses() async {
    try {
      print('Loading existing licenses...');
      final licenses = await _vehicleService.getAllLicenseNumbers();
      print('Loaded ${licenses.length} licenses: $licenses');

      if (mounted) {
        setState(() {
          _existingLicenses = licenses;
        });
        print('Updated _existingLicenses: $_existingLicenses');
      }
    } catch (e) {
      print('Error loading licenses: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการโหลดรายการทะเบียน: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _licenseController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source, String type) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          switch (type) {
            case 'registration':
              _registrationImage = File(image.path);
              break;
            case 'compulsory':
              _compulsoryInsuranceImage = File(image.path);
              break;
            case 'insurance':
              _carInsuranceImage = File(image.path);
              break;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เกิดข้อผิดพลาดในการเลือกรูปภาพ: $e')),
        );
      }
    }
  }

  void _showImageSourceDialog(String type, String title) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF203A43),
          title: Text(
            'เลือกแหล่งรูปภาพ',
            style: TextStyle(color: Colors.white),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.white),
                title: const Text(
                  'ถ่ายรูป',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera, type);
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
                  _pickImage(ImageSource.gallery, type);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _loadExistingVehicleData(String licenseNumber) async {
    if (licenseNumber.isEmpty) return;

    try {
      setState(() {
        _isLoading = true;
      });

      final vehicle = await _vehicleService.getVehicleByLicense(licenseNumber);

      if (mounted && vehicle != null) {
        // ไม่โหลดรูปภาพเก่า เพื่อให้ผู้ใช้อัปโหลดรูปใหม่
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('โหลดข้อมูลทะเบียน $licenseNumber สำเร็จ'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการโหลดข้อมูล: $e'),
            backgroundColor: Colors.red,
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

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      String? registrationUrl;
      String? compulsoryUrl;
      String? insuranceUrl;

      final licenseNumber = _licenseController.text.trim();

      // ตรวจสอบว่าทะเบียนมีอยู่แล้วหรือไม่ (สำหรับการสร้างใหม่)
      if (!_isUpdate && _selectedLicense == null) {
        final exists = await _vehicleService.vehicleExists(licenseNumber);
        if (exists) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'หมายเลขทะเบียนนี้มีอยู่แล้ว กรุณาเลือกจากรายการหรือใช้หมายเลขอื่น',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
          setState(() {
            _isLoading = false;
          });
          return;
        }
      }

      // อัปโหลดรูปภาพ
      if (_registrationImage != null) {
        registrationUrl = await _vehicleService.uploadImage(
          _registrationImage!,
          licenseNumber,
          'registration',
        );
      }

      if (_compulsoryInsuranceImage != null) {
        compulsoryUrl = await _vehicleService.uploadImage(
          _compulsoryInsuranceImage!,
          licenseNumber,
          'compulsory',
        );
      }

      if (_carInsuranceImage != null) {
        insuranceUrl = await _vehicleService.uploadImage(
          _carInsuranceImage!,
          licenseNumber,
          'insurance',
        );
      }

      // สร้างข้อมูลรถ
      final vehicle = Vehicle(
        id: _isUpdate ? widget.existingVehicle!.id : '', // ใช้ id เดิมหากอัปเดต หรือให้ Firebase generate
        licenseNumber: licenseNumber,
        registrationImageUrl:
            registrationUrl ??
            (_isUpdate ? widget.existingVehicle?.registrationImageUrl : null),
        compulsoryInsuranceImageUrl:
            compulsoryUrl ??
            (_isUpdate
                ? widget.existingVehicle?.compulsoryInsuranceImageUrl
                : null),
        carInsuranceImageUrl:
            insuranceUrl ??
            (_isUpdate ? widget.existingVehicle?.carInsuranceImageUrl : null),
        createdAt: _isUpdate
            ? widget.existingVehicle!.createdAt
            : DateTime.now(),
        createdBy: widget.member.id.toString(),
      );

      // บันทึกหรืออัปเดทข้อมูล
      if (_isUpdate || _selectedLicense != null) {
        await _vehicleService.updateVehicle(vehicle);
      } else {
        await _vehicleService.addVehicle(vehicle);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isUpdate || _selectedLicense != null
                  ? 'อัปเดทข้อมูลทะเบียนรถสำเร็จ'
                  : 'บันทึกข้อมูลทะเบียนรถสำเร็จ',
            ),
            backgroundColor: Colors.green,
          ),
        );

        // กลับไปหน้าหลักหลังจากบันทึกสำเร็จ
        Navigator.popUntil(context, (route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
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

  Widget _buildImageCard(File? image, String title, String type) {
    return SizedBox(
      width: double.infinity,
      child: GlassCard(
        onTap: () => _showImageSourceDialog(type, title),
        child: Container(
          height: 120,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: Colors.white.withOpacity(0.3)),
          ),
          child: image != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Stack(
                    children: [
                      Image.file(
                        image,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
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
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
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
          title: Text(
            _isUpdate ? 'แก้ไขข้อมูลทะเบียนรถ' : 'ลงทะเบียนรถใหม่',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Info
                  GlassContainer(
                    child: Row(
                      children: [
                        Icon(
                          _isUpdate ? Icons.edit : Icons.directions_car,
                          color: Colors.white,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isUpdate
                                    ? 'แก้ไขข้อมูลทะเบียนรถ'
                                    : 'ลงทะเบียนรถใหม่',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                _isUpdate
                                    ? 'อัปเดทข้อมูลและเอกสารทะเบียนรถ'
                                    : 'กรุณากรอกข้อมูลและอัปโหลดเอกสาร',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // License Number Input
                  const Text(
                    'หมายเลขทะเบียนรถ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),

                  if (_isUpdate)
                    // กรณีแก้ไข แสดงเป็น TextField อ่านอย่างเดียว
                    GlassTextField(
                      label: 'หมายเลขทะเบียนรถ',
                      controller: _licenseController,
                      prefixIcon: Icons.confirmation_number,
                      enabled: false,
                    )
                  else
                    // กรณีสร้างใหม่ แสดงเป็น ComboBox
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GlassComboBox(
                          label: 'หมายเลขทะเบียนรถ',
                          hintText: 'พิมพ์หมายเลขทะเบียนหรือเลือกจากรายการ',
                          value: _licenseController.text,
                          items: _existingLicenses,
                          prefixIcon: Icons.confirmation_number,
                          onChanged: (value) {
                            print('ComboBox value changed: $value');
                            setState(() {
                              _licenseController.text = value ?? '';
                              _selectedLicense =
                                  _existingLicenses.contains(value)
                                  ? value
                                  : null;
                            });

                            if (_selectedLicense != null) {
                              _loadExistingVehicleData(_selectedLicense!);
                            }
                          },
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'กรุณากรอกหมายเลขทะเบียนรถ';
                            }
                            return null;
                          },
                        ),
                        // Debug info
                        if (_existingLicenses.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'พบทะเบียน ${_existingLicenses.length} รายการ',
                              style: TextStyle(
                                color: Colors.green.withOpacity(0.7),
                                fontSize: 10,
                              ),
                            ),
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'ไม่พบทะเบียนที่มีอยู่',
                              style: TextStyle(
                                color: Colors.orange.withOpacity(0.7),
                                fontSize: 10,
                              ),
                            ),
                          ),
                      ],
                    ),

                  if (_selectedLicense != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.orange.withOpacity(0.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            color: Colors.orange,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'คุณกำลังอัปเดทข้อมูลทะเบียน $_selectedLicense',
                              style: const TextStyle(
                                color: Colors.orange,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 32),

                  // Documents Section
                  const Text(
                    'เอกสารประกอบ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Registration Document
                  const Text(
                    'สำเนาทะเบียนรถ',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  _buildImageCard(
                    _registrationImage,
                    'อัปโหลดสำเนาทะเบียนรถ',
                    'registration',
                  ),

                  const SizedBox(height: 16),

                  // Compulsory Insurance
                  const Text(
                    'พ.ร.บ.',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  _buildImageCard(
                    _compulsoryInsuranceImage,
                    'อัปโหลดพ.ร.บ.',
                    'compulsory',
                  ),

                  const SizedBox(height: 16),

                  // Car Insurance
                  const Text(
                    'ประกันรถยนต์',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  _buildImageCard(
                    _carInsuranceImage,
                    'อัปโหลดประกันรถยนต์',
                    'insurance',
                  ),

                  const SizedBox(height: 32),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    child: GlassButton(
                      text: _isLoading
                          ? 'กำลังบันทึก...'
                          : (_isUpdate || _selectedLicense != null
                                ? 'อัปเดทข้อมูล'
                                : 'บันทึกข้อมูล'),
                      onPressed: _isLoading ? null : _submitForm,
                      isLoading: _isLoading,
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
