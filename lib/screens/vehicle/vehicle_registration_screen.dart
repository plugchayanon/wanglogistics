import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../models/vehicle.dart';
import '../../models/member.dart';
import '../../services/vehicle_service.dart';

class VehicleRegistrationScreen extends StatefulWidget {
  final Member member;
  final Vehicle? vehicle; // เพิ่มเพื่อรองรับการแก้ไข

  const VehicleRegistrationScreen({
    super.key, 
    required this.member,
    this.vehicle, // Optional สำหรับการแก้ไข
  });

  @override
  State<VehicleRegistrationScreen> createState() =>
      _VehicleRegistrationScreenState();
}

class _VehicleRegistrationScreenState extends State<VehicleRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _licenseController = TextEditingController();
  final VehicleService _vehicleService = VehicleService();
  final ImagePicker _picker = ImagePicker();

  final List<File> _registrationFiles = [];
  final List<File> _compulsoryInsuranceFiles = [];
  final List<File> _carInsuranceFiles = [];

  String? _selectedVehicleType;
  final List<String> _vehicleTypes = [
    'รถวังเภสัช',
    'รถร่วมวังเภสัช',
  ];

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadVehicleData();
  }

  // โหลดข้อมูลรถเมื่อแก้ไข
  void _loadVehicleData() {
    if (widget.vehicle != null) {
      _licenseController.text = widget.vehicle!.licenseNumber;
      _selectedVehicleType = widget.vehicle!.vehicleType;
      setState(() {});
    }
  }

  @override
  void dispose() {
    _licenseController.dispose();
    super.dispose();
  }

  Future<void> _pickImages(ImageSource source, String type) async {
    try {
      if (source == ImageSource.camera) {
        final XFile? image = await _picker.pickImage(
          source: source,
          maxWidth: 1920,
          maxHeight: 1080,
          imageQuality: 85,
        );

        if (image != null) {
          setState(() {
            _addFileToList(File(image.path), type);
          });
        }
      } else {
        final List<XFile> images = await _picker.pickMultiImage(
          maxWidth: 1920,
          maxHeight: 1080,
          imageQuality: 85,
        );

        if (images.isNotEmpty) {
          setState(() {
            for (var image in images) {
              _addFileToList(File(image.path), type);
            }
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เกิดข้อผิดพลาดในการเลือกรูปภาพ: $e')),
        );
      }
    }
  }

  Future<void> _pickFiles(String type) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'doc', 'docx'],
      );

      if (result != null) {
        setState(() {
          for (var file in result.files) {
            if (file.path != null) {
              _addFileToList(File(file.path!), type);
            }
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เกิดข้อผิดพลาดในการเลือกไฟล์: $e')),
        );
      }
    }
  }

  void _addFileToList(File file, String type) {
    switch (type) {
      case 'registration':
        _registrationFiles.add(file);
        break;
      case 'compulsory':
        _compulsoryInsuranceFiles.add(file);
        break;
      case 'insurance':
        _carInsuranceFiles.add(file);
        break;
    }
  }

  void _removeFile(int index, String type) {
    setState(() {
      switch (type) {
        case 'registration':
          _registrationFiles.removeAt(index);
          break;
        case 'compulsory':
          _compulsoryInsuranceFiles.removeAt(index);
          break;
        case 'insurance':
          _carInsuranceFiles.removeAt(index);
          break;
      }
    });
  }

  void _showFileSourceDialog(String type, String title) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF203A43),
          title: Text(
            'เลือกแหล่งไฟล์',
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
                  _pickImages(ImageSource.camera, type);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.white),
                title: const Text(
                  'เลือกรูปภาพ (หลายรูป)',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickImages(ImageSource.gallery, type);
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder, color: Colors.white),
                title: const Text(
                  'เลือกไฟล์ (PDF, DOC, รูปภาพ)',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickFiles(type);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedVehicleType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('กรุณาเลือกชนิดของรถ'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      List<String> registrationUrls = [];
      List<String> compulsoryUrls = [];
      List<String> insuranceUrls = [];

      final licenseNumber = _licenseController.text.trim();

      // อัปโหลดไฟล์ทะเบียนรถ
      for (int i = 0; i < _registrationFiles.length; i++) {
        final url = await _vehicleService.uploadImage(
          _registrationFiles[i],
          licenseNumber,
          'registration_$i',
        );
        if (url != null) registrationUrls.add(url);
      }

      // อัปโหลดไฟล์พ.ร.บ.
      for (int i = 0; i < _compulsoryInsuranceFiles.length; i++) {
        final url = await _vehicleService.uploadImage(
          _compulsoryInsuranceFiles[i],
          licenseNumber,
          'compulsory_$i',
        );
        if (url != null) compulsoryUrls.add(url);
      }

      // อัปโหลดไฟล์ประกันรถ
      for (int i = 0; i < _carInsuranceFiles.length; i++) {
        final url = await _vehicleService.uploadImage(
          _carInsuranceFiles[i],
          licenseNumber,
          'insurance_$i',
        );
        if (url != null) insuranceUrls.add(url);
      }

      // สร้างข้อมูลรถ
      final vehicle = Vehicle(
        id: '', // Firebase จะ generate id ให้
        licenseNumber: licenseNumber,
        vehicleType: _selectedVehicleType,
        registrationImageUrl: registrationUrls.isNotEmpty ? registrationUrls.first : null,
        compulsoryInsuranceImageUrl: compulsoryUrls.isNotEmpty ? compulsoryUrls.first : null,
        carInsuranceImageUrl: insuranceUrls.isNotEmpty ? insuranceUrls.first : null,
        createdAt: DateTime.now(),
        createdBy: widget.member.id.toString(),
      );

      // บันทึกข้อมูล
      await _vehicleService.addVehicle(vehicle);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.vehicle != null 
              ? 'อัปเดตข้อมูลทะเบียนรถสำเร็จ' 
              : 'บันทึกข้อมูลทะเบียนรถสำเร็จ'),
            backgroundColor: Colors.green,
          ),
        );

        // ล้างฟอร์มหากเป็นการลงทะเบียนใหม่
        if (widget.vehicle == null) {
          _licenseController.clear();
          setState(() {
            _selectedVehicleType = null;
            _registrationFiles.clear();
            _compulsoryInsuranceFiles.clear();
            _carInsuranceFiles.clear();
          });
          // กลับไปหน้าก่อนหน้าพร้อมส่งผลลัพธ์
          Navigator.of(context).pop(true);
        } else {
          // หากเป็นการแก้ไข ให้กลับไปหน้าก่อนหน้า
          Navigator.of(context).pop(true); // ส่ง true เพื่อบอกว่าอัปเดตแล้ว
        }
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

  Widget _buildFileCard(List<File> files, String title, String type) {
    return Column(
      children: [
        // Add files button
        SizedBox(
          width: double.infinity,
          child: GlassCard(
            onTap: () => _showFileSourceDialog(type, title),
            child: Container(
              height: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withOpacity(0.3)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add,
                    color: Colors.white54,
                    size: 24,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'เพิ่ม$title',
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
        ),
        // Files list
        if (files.isNotEmpty) ...[
          const SizedBox(height: 8),
          ...files.asMap().entries.map((entry) {
            int index = entry.key;
            File file = entry.value;
            String fileName = file.path.split('/').last;
            bool isImage = fileName.toLowerCase().endsWith('.jpg') ||
                fileName.toLowerCase().endsWith('.jpeg') ||
                fileName.toLowerCase().endsWith('.png');

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.white.withOpacity(0.1),
                    child: Icon(
                      isImage ? Icons.image : Icons.description,
                      color: Colors.white70,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    fileName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    isImage ? 'รูปภาพ' : 'เอกสาร',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 12,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete,
                      color: Colors.red,
                      size: 20,
                    ),
                    onPressed: () => _removeFile(index, type),
                  ),
                ),
              ),
            );
          }),
        ],
      ],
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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(
              Icons.arrow_back_ios,
              color: Colors.white,
            ),
          ),
          title: Text(
            widget.vehicle != null ? 'แก้ไขข้อมูลรถ' : 'ลงทะเบียนรถใหม่',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
                        const Icon(
                          Icons.directions_car,
                          color: Colors.white,
                          size: 32,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.vehicle != null ? 'แก้ไขข้อมูลรถ' : 'ลงทะเบียนรถใหม่',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                widget.vehicle != null 
                                  ? 'แก้ไขข้อมูลรถและอัปเดทเอกสาร'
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
                  GlassTextField(
                    label: 'หมายเลขทะเบียนรถ',
                    controller: _licenseController,
                    hintText: 'เช่น กข 1234',
                    prefixIcon: Icons.confirmation_number,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'กรุณากรอกหมายเลขทะเบียนรถ';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Vehicle Type Selection
                  const Text(
                    'ชนิดของรถ',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: Colors.white.withOpacity(0.1),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedVehicleType,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: InputBorder.none,
                        hintText: 'เลือกชนิดของรถ',
                        hintStyle: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                        ),
                        prefixIcon: const Icon(
                          Icons.local_shipping,
                          color: Colors.white70,
                        ),
                      ),
                      dropdownColor: const Color(0xFF203A43),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                      ),
                      items: _vehicleTypes.map((String type) {
                        return DropdownMenuItem<String>(
                          value: type,
                          child: Text(
                            type,
                            style: const TextStyle(color: Colors.white),
                          ),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        setState(() {
                          _selectedVehicleType = newValue;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'กรุณาเลือกชนิดของรถ';
                        }
                        return null;
                      },
                    ),
                  ),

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
                  _buildFileCard(
                    _registrationFiles,
                    'สำเนาทะเบียนรถ',
                    'registration',
                  ),

                  const SizedBox(height: 16),

                  // Compulsory Insurance
                  const Text(
                    'พ.ร.บ.',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  _buildFileCard(
                    _compulsoryInsuranceFiles,
                    'พ.ร.บ.',
                    'compulsory',
                  ),

                  const SizedBox(height: 16),

                  // Car Insurance
                  const Text(
                    'ประกันรถยนต์',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  _buildFileCard(
                    _carInsuranceFiles,
                    'ประกันรถยนต์',
                    'insurance',
                  ),

                  const SizedBox(height: 32),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    child: GlassButton(
                      text: _isLoading 
                        ? 'กำลังบันทึก...' 
                        : widget.vehicle != null 
                          ? 'อัปเดตข้อมูล' 
                          : 'บันทึกข้อมูล',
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
