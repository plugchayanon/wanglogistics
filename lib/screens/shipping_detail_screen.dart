import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';
import 'dart:io';
import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/shipping_item.dart';
import '../../services/shipping_service.dart';
import '../../services/timeline_service.dart';
import '../../models/member.dart';
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../../screens/qr/global_qr_scanner_screen.dart';
import '../../utils/ui_utils.dart';
import '../../services/image_compression_service.dart';
import '../../utils/design_system.dart';
import '../../widgets/vehicle_schedule/vehicle_schedule_widgets.dart';

class ShippingDetailScreen extends StatefulWidget {
  final ShippingItem shippingItem;
  final Member member;

  const ShippingDetailScreen({
    super.key,
    required this.shippingItem,
    required this.member,
  });

  @override
  State<ShippingDetailScreen> createState() => _ShippingDetailScreenState();
}

class _ShippingDetailScreenState extends State<ShippingDetailScreen> {
  final ShippingService _shippingService = ShippingService();
  final TimelineService _timelineService = TimelineService();
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _scannerController =
      TextEditingController(); // สำหรับ TextField สแกน
  final ImagePicker _imagePicker = ImagePicker();
  final SignatureController _signatureController = SignatureController(
    penStrokeWidth: 2,
    penColor: Colors.blue,
    exportBackgroundColor: Colors.white,
  );

  List<String> _packagePhotos = []; // รูปลัง
  List<String> _storePhotos = []; // รูปร้านลูกค้า
  bool _isLoading = false;
  late ShippingItem _currentItem;
  Uint8List? _signatureData; // เก็บข้อมูลลายเซ็น

  // การสแกน shipment
  Map<String, bool> _scannedShipments = {}; // shipmentNo -> isScanned
  Set<String> _requiredShipments = {}; // shipment ที่ต้องสแกน
  
  // สำหรับแสดง compression progress
  bool _isCompressing = false;
  String _compressionStatus = '';
  int _currentPhotoIndex = 0;
  int _totalPhotosToCompress = 0;

  @override
  void initState() {
    super.initState();
    print('🚀 ShippingDetailScreen initializing...');

    _currentItem = widget.shippingItem;
    _noteController.text = _currentItem.deliveryNote ?? '';

    // แยกรูปภาพเป็น 2 ประเภท (เริ่มต้นเป็นรายการว่าง)
    _packagePhotos = [];
    _storePhotos = [];

    // เตรียมข้อมูล shipment ที่ต้องสแกน
    _initializeShipmentScanning();

    print('✅ ShippingDetailScreen initialized');
    print('   - ShippingService: ${_shippingService.runtimeType}');
    print('   - TimelineService: ${_timelineService.runtimeType}');
    print(
      '   - Current item: ${_currentItem.memCode} - ${_currentItem.memName}',
    );
    print('   - Required shipments: ${_requiredShipments.length}');
  }

  void _initializeShipmentScanning() {
    // แยก shipment numbers
    for (final shipment in _currentItem.shipmentNumbers) {
      _requiredShipments.add(shipment.trim());
      _scannedShipments[shipment.trim()] = false;
    }
    print('📦 Required shipments: ${_requiredShipments.toList()}');
  }

  @override
  void dispose() {
    _noteController.dispose();
    _scannerController.dispose();
    _signatureController.dispose();
    super.dispose();
  }

  // ถ่ายรูปแยกตามประเภท
  Future<void> _takePicture(String photoType) async {
    print('📸 Starting photo capture for type: $photoType');

    try {
      final XFile? image = await _imagePicker
          .pickImage(
            source: ImageSource.camera,
            maxWidth: 1920,
            maxHeight: 1920,
            imageQuality: 85,
          )
          .timeout(Duration(seconds: 30));

      if (image != null) {
        print('✅ Photo captured successfully: ${image.path}');
        setState(() {
          if (photoType == 'package') {
            _packagePhotos.add(image.path);
            print(
              '   - Added to package photos (total: ${_packagePhotos.length})',
            );
          } else if (photoType == 'store') {
            _storePhotos.add(image.path);
            print('   - Added to store photos (total: ${_storePhotos.length})');
          }
        });
      } else {
        print('⚠️ Photo capture cancelled by user');
      }
    } on TimeoutException catch (e) {
      print('🕐 Photo capture timeout: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('หมดเวลาการถ่ายรูป กรุณาลองใหม่'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      print('❌ Photo capture error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ไม่สามารถถ่ายรูปได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ลบรูปภาพแยกตามประเภท
  Future<void> _removePhoto(int index, String photoType) async {
    setState(() {
      if (photoType == 'package') {
        _packagePhotos.removeAt(index);
      } else if (photoType == 'store') {
        _storePhotos.removeAt(index);
      }
    });
  }

  // เปิดกล้องสแกน QR Code
  void _openQRScanner() async {
    print('📱 Opening QR scanner...');

    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (context) => GlobalQRScannerScreen(
            onQRScanned: (scannedData) async {
              print('📷 QR data received: "$scannedData"');
              if (mounted) {
                UIUtils.hideKeyboard(context);
                await _validateScannedShipment(scannedData);
              }
            },
          ),
        ),
      );
      print('📱 QR scanner closed');
    } catch (e) {
      print('❌ QR scanner error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถเปิดกล้องสแกน QR ได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // จัดการข้อมูลจาก hardware scanner (เหมือนหน้า pickup)
  void _handleHardwareScannerInput(String character) {
    if (character == '\n' || character == '\r') {
      // เมื่อได้รับ Enter จาก scanner
      final scannedData = _scannerController.text.trim();
      if (scannedData.isNotEmpty) {
        _validateScannedShipment(scannedData);
        _scannerController.clear();
      }
    } else {
      // เพิ่มตัวอักษรที่สแกนได้ลงใน TextField
      if (mounted) {
        setState(() {
          _scannerController.text += character;
        });
      }
    }
  }

  // ตรวจสอบ shipment ที่สแกน
  Future<void> _validateScannedShipment(String scannedData) async {
    final trimmedData = scannedData.trim();

    if (trimmedData.isEmpty) {
      print('⚠️ Empty scanned data received');
      return;
    }

    print('🔍 Validating scanned shipment: "$trimmedData"');
    print('   - Required shipments: ${_requiredShipments.toList()}');
    print(
      '   - Already scanned: ${_scannedShipments.keys.where((k) => _scannedShipments[k] == true).toList()}',
    );

    if (_requiredShipments.contains(trimmedData)) {
      // ตรวจสอบว่าเคยสแกนแล้วหรือไม่
      if (_scannedShipments[trimmedData] == true) {
        print('⚠️ Shipment already scanned: $trimmedData');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('⚠️ $trimmedData ถูกสแกนแล้ว'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }

      setState(() {
        _scannedShipments[trimmedData] = true;
      });

      final scannedCount = _scannedShipments.values
          .where((scanned) => scanned)
          .length;
      final totalCount = _requiredShipments.length;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ สแกนสำเร็จ: $trimmedData ($scannedCount/$totalCount)',
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );

      print('📊 Scanned progress: $scannedCount/$totalCount');
      print('✅ Shipment validation successful: $trimmedData');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Shipment "$trimmedData" ไม่อยู่ในรายการนี้'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
      print('❌ Invalid shipment: "$trimmedData" not in required list');
      print('   - Available: ${_requiredShipments.toList()}');
    }
  }

  // Helper methods สำหรับการแสดงผล
  Color _getDataTypeColor() {
    switch (_currentItem.dataType) {
      case 'goods':
        return Colors.blue;
      case 'invoices':
        return Colors.purple;
      default:
        return Colors.blue; // default สำหรับข้อมูลเก่า
    }
  }

  String _getDataTypeLabel() {
    switch (_currentItem.dataType) {
      case 'goods':
        return 'ลังสินค้า';
      case 'invoices':
        return 'ใบวางบิล';
      default:
        return 'สินค้า'; // default สำหรับข้อมูลเก่า
    }
  }

  // TextField สำหรับสแกน shipment number (เหมือนหน้า pickup)
  Widget _buildScannerTextField() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.qr_code, color: Colors.blue, size: 18),
              const SizedBox(width: 8),
              Text(
                'สแกน Shipment Number',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: RawKeyboardListener(
                    focusNode: FocusNode(),
                    autofocus:
                        true, // เปิดใช้ auto focus เพื่อรับข้อมูลจาก hardware scanner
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
                      controller: _scannerController,
                      readOnly: true, // ป้องกันการพิมพ์จากคีบอร์ด
                      enableInteractiveSelection:
                          false, // ป้องกันการเลือกและคัดลอกข้อความ
                      onChanged: (value) {
                        // Just trigger UI rebuild for suffix icon
                        if (mounted) {
                          setState(() {});
                        }
                      },
                      onSubmitted: (value) async {
                        if (value.isNotEmpty) {
                          await _validateScannedShipment(value);
                          _scannerController.clear();
                        }
                      },
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'สแกน Shipment Number',
                        hintStyle: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                        ),
                        prefixIcon: Icon(
                          Icons.qr_code,
                          color: Colors.white.withOpacity(0.7),
                        ),
                        suffixIcon: _scannerController.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.send,
                                  color: Colors.blue.withOpacity(0.8),
                                ),
                                onPressed: () async {
                                  if (_scannerController.text.isNotEmpty) {
                                    await _validateScannedShipment(
                                      _scannerController.text,
                                    );
                                    _scannerController.clear();
                                  }
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withOpacity(0.5)),
                ),
                child: IconButton(
                  onPressed: _openQRScanner,
                  icon: Icon(
                    Icons.camera_alt,
                    color: Colors.blue[300],
                    size: 20,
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

  // แสดง shipment numbers ในรูปแบบ grid
  Widget _buildShipmentGrid() {
    final shipments = _currentItem.shipmentNumbers;
    final dataTypeColor = _getDataTypeColor();

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 3.2,
      ),
      itemCount: shipments.length,
      itemBuilder: (context, index) {
        final shipment = shipments[index];
        final isScanned = _scannedShipments[shipment.trim()] ?? false;
        final baseColor = isScanned ? Colors.green : dataTypeColor;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: baseColor.withOpacity(0.25),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: baseColor.withOpacity(0.6), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: baseColor.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isScanned) ...[
                const Icon(Icons.check_circle, color: Colors.green, size: 18),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  shipment,
                  style: TextStyle(
                    color: isScanned ? Colors.green : dataTypeColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ตรวจสอบว่าสแกน shipment ครบแล้วหรือยัง
  bool get _isAllShipmentsScanned {
    return _scannedShipments.values.every((scanned) => scanned);
  }

  // นับจำนวนที่สแกนแล้ว
  int get _scannedCount {
    return _scannedShipments.values.where((scanned) => scanned).length;
  }

  // ✅ ฟังก์ชันดึงข้อมูล GPS Location
  Future<Position?> _getCurrentLocation() async {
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

      print('✅ GPS location obtained: ${position.latitude}, ${position.longitude} (accuracy: ${position.accuracy}m)');
      return position;
      
    } on TimeoutException catch (e) {
      print('⏰ GPS timeout: $e');
      return null;
    } catch (e) {
      print('❌ Error getting GPS location: $e');
      return null;
    }
  }

  // ✅ ส่งข้อมูลไปยัง API แบบ multipart/form-data
  Future<void> _sendDeliveryToAPI({
    required String userId,
    required String routeCode,
    required Position? position,
    required String memCode,
    required List<String> scannedShipments,
    required List<String> packagePhotosPaths,
    required List<String> storePhotosPaths,
    required Uint8List? signatureData,
  }) async {
    print('🌐 ═══════════════════════════════════════════════════');
    print('🌐 _sendDeliveryToAPI() with multipart/form-data');
    print('🌐 Parameters:');
    print('   - userId: $userId');
    print('   - routeCode: $routeCode');
    print('   - position: ${position != null ? "lat=${position.latitude}, lng=${position.longitude}" : "null"}');
    print('   - memCode: $memCode');
    print('   - scannedShipments: ${scannedShipments.length}');
    print('   - packagePhotos: ${packagePhotosPaths.length}');
    print('   - storePhotos: ${storePhotosPaths.length}');
    print('   - signatureData: ${signatureData != null ? "✅ available (${signatureData.length} bytes)" : "❌ null"}');
    print('🌐 ═══════════════════════════════════════════════════');

    try {
      final apiUrl = 'https://www.wangpharma.com/API/1061/confirm.php';
      
      // 📦 สร้าง multipart request
      var request = http.MultipartRequest('POST', Uri.parse(apiUrl));
      
      // 📝 เพิ่ม JSON data เป็น field เดียว
      final jsonData = {
        'userId': userId,
        'routeCode': routeCode,
        if (position != null) 'location': {
          'latitude': position.latitude,
          'longitude': position.longitude,
        },
        'delivery': {
          'customer': {
            'memCode': memCode,
          },
          'shipments': scannedShipments.map((shipmentNo) => {
            'shipmentNo': shipmentNo,
            'status': 'delivered',
          }).toList(),
        },
      };
      
      request.fields['data'] = json.encode(jsonData);
      
      print('📝 JSON data added to field "data"');
      print('   - userId: $userId');
      print('   - routeCode: $routeCode');
      print('   - memCode: $memCode');
      print('   - shipments: ${scannedShipments.length}');
      if (position != null) {
        print('   - location: (${position.latitude}, ${position.longitude})');
      }
      
      // 📦 เพิ่มรูปลัง (Package Photos)
      for (int i = 0; i < packagePhotosPaths.length; i++) {
        final file = File(packagePhotosPaths[i]);
        if (await file.exists()) {
          final fileName = 'package_${i + 1}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          
          request.files.add(
            await http.MultipartFile.fromPath(
              'packagePhotos[]',
              file.path,
              filename: fileName,
            ),
          );
          
          final fileSize = await file.length();
          print('   ✅ Package photo ${i + 1}: $fileName (${(fileSize / 1024).toStringAsFixed(2)} KB)');
        }
      }
      
      // 🏪 เพิ่มรูปร้าน (Store Photos)
      for (int i = 0; i < storePhotosPaths.length; i++) {
        final file = File(storePhotosPaths[i]);
        if (await file.exists()) {
          final fileName = 'store_${i + 1}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          
          request.files.add(
            await http.MultipartFile.fromPath(
              'storePhotos[]',
              file.path,
              filename: fileName,
            ),
          );
          
          final fileSize = await file.length();
          print('   ✅ Store photo ${i + 1}: $fileName (${(fileSize / 1024).toStringAsFixed(2)} KB)');
        }
      }
      
      // 🖊️ เพิ่มลายเซ็น (Signature)
      if (signatureData != null) {
        final fileName = 'signature_${DateTime.now().millisecondsSinceEpoch}.png';
        
        request.files.add(
          http.MultipartFile.fromBytes(
            'signature',
            signatureData,
            filename: fileName,
          ),
        );
        
        print('   ✅ Signature: $fileName (${(signatureData.length / 1024).toStringAsFixed(2)} KB)');
      }
      
      print('📡 Sending multipart request...');
      print('   - Total files: ${request.files.length}');
      print('   - Total fields: ${request.fields.length}');
      
      // 🚀 ส่ง request
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 90),
        onTimeout: () {
          throw TimeoutException('Request timeout after 90 seconds');
        },
      );
      
      final response = await http.Response.fromStream(streamedResponse);
      
      print('📡 ═══════════════════════════════════════════════════');
      print('📡 Response Status: ${response.statusCode}');
      print('📡 Response Body: ${response.body}');
      print('📡 ═══════════════════════════════════════════════════');
      
      if (response.statusCode == 200) {
        print('✅ Delivery confirmed successfully');
        try {
          final responseData = json.decode(response.body);
          print('📊 Parsed response: ${json.encode(responseData)}');
        } catch (e) {
          print('⚠️ Could not parse response as JSON: $e');
        }
      } else {
        throw Exception('API error: ${response.statusCode}');
      }
      
    } on TimeoutException catch (e) {
      print('❌ Timeout: $e');
      rethrow;
    } catch (e, stackTrace) {
      print('❌ Error: $e');
      print('Stack trace: $stackTrace');
      rethrow;
    } finally {
      print('🌐 _sendDeliveryToAPI() completed');
    }
  }

  // ตรวจสอบข้อมูลก่อนบันทึก
  bool _validateBeforeSave() {
    print('🔍 Validating data before save...');

    // ✅ ตรวจสอบว่ามี shipment numbers
    if (_currentItem.shipmentNumbers.isEmpty) {
      print('❌ No shipment numbers found');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('❌ ไม่มี shipment numbers')));
      return false;
    }

    // ✅ ตรวจสอบว่าสแกน shipment ครบทุกตัว
    if (!_isAllShipmentsScanned) {
      final unscannedShipments = _scannedShipments.entries
          .where((entry) => !entry.value)
          .map((entry) => entry.key)
          .toList();
      
      print('❌ Not all shipments scanned');
      print('   Unscanned: ${unscannedShipments.join(", ")}');
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ กรุณาสแกน Shipment ให้ครบทุกตัว\nยังไม่ได้สแกน: ${unscannedShipments.join(", ")}',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
      return false;
    }

    // ✅ ตรวจสอบว่ามีรูปภาพทั้ง 2 ประเภท
    if (_packagePhotos.isEmpty || _storePhotos.isEmpty) {
      print('❌ Missing required photos');
      print('   - Package photos: ${_packagePhotos.length}');
      print('   - Store photos: ${_storePhotos.length}');
      
      String missingPhotoType = '';
      if (_packagePhotos.isEmpty && _storePhotos.isEmpty) {
        missingPhotoType = 'รูปลังและรูปร้าน';
      } else if (_packagePhotos.isEmpty) {
        missingPhotoType = 'รูปลัง';
      } else {
        missingPhotoType = 'รูปร้าน';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ กรุณาถ่าย$missingPhotoTypeให้ครบ'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
      return false;
    }

    // ✅ ตรวจสอบว่ามีลายเซ็น
    if (_signatureData == null) {
      // ตรวจสอบว่ามีการวาดแต่ยังไม่บันทึก
      if (!_signatureController.isEmpty) {
        print('❌ Signature drawn but not saved');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณากดปุ่ม "บันทึก" ลายเซ็นก่อน'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      } else {
        print('❌ No signature captured');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ กรุณาให้ลูกค้าเซ็นชื่อยืนยันการรับสินค้า'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return false;
    }

    print('✅ Pre-save validation passed');
    print('   - All shipments scanned: ${_isAllShipmentsScanned}');
    print('   - Package photos: ${_packagePhotos.length}');
    print('   - Store photos: ${_storePhotos.length}');
    print('   - Has signature: ${_signatureData != null}');
    return true;
  }

  Future<void> _saveDeliveryInfo() async {
    print('🚀 Starting save delivery info process...');
    print('📋 Delivery Summary:');
    print('   - Customer: ${_currentItem.memName} (${_currentItem.memCode})');
    print('   - Shipment Numbers: ${_currentItem.shipmentNumbers}');
    print('   - Required Shipments: ${_requiredShipments.toList()}');
    print(
      '   - Scanned Shipments: ${_scannedShipments.keys.where((k) => _scannedShipments[k] == true).toList()}',
    );
    print('   - Package Photos: ${_packagePhotos.length}');
    print('   - Store Photos: ${_storePhotos.length}');
    print('   - Has Signature: ${_signatureData != null}');
    print('   - Note Length: ${_noteController.text.trim().length} chars');

    // ✅ ตรวจสอบข้อมูลก่อนบันทึก (บังคับทุกเงื่อนไข)
    if (!_validateBeforeSave()) {
      print('❌ Validation failed - aborting save');
      return;
    }

    print('✅ All validations passed - proceeding with save');

    setState(() {
      _isLoading = true;
    });

    // ✅ ดึง GPS Location ก่อนบันทึก
    Position? gpsPosition;
    try {
      gpsPosition = await _getCurrentLocation();
      if (gpsPosition != null) {
        print('📍 GPS location captured for delivery');
      } else {
        print('⚠️ GPS location not available for delivery');
      }
    } catch (e) {
      print('⚠️ GPS error (non-blocking): $e');
      gpsPosition = null;
    }

    try {
      // ตรวจสอบการเชื่อมต่อ network ก่อน
      print('🌐 Starting save operation...');
      print('✅ ShippingService is ready');
      
      // 📸 Step 1: Compress รูปภาพแต่ละประเภทแยกกัน
      print('📸 Step 1: Compressing photos...');
      
      // 1.1 Compress Package Photos
      final compressedPackagePhotos = <String>[];
      if (_packagePhotos.isNotEmpty) {
        setState(() {
          _isCompressing = true;
          _totalPhotosToCompress = _packagePhotos.length + _storePhotos.length;
          _currentPhotoIndex = 0;
        });
        
        print('   📦 Compressing ${_packagePhotos.length} package photos...');
        for (int i = 0; i < _packagePhotos.length; i++) {
          setState(() {
            _currentPhotoIndex = i + 1;
            _compressionStatus = 'กำลังบีบอัดรูปลังที่ ${i + 1}/${_packagePhotos.length}...';
          });
          
          try {
            final originalFile = File(_packagePhotos[i]);
            final originalInfo = await ImageCompressionService.getFileInfo(originalFile);
            print('     📦 Package photo ${i + 1}: ${originalInfo['formatted']}');
            
            final compressedFile = await ImageCompressionService.compressForUpload(originalFile)
                .timeout(Duration(seconds: 10));
            
            if (compressedFile != null) {
              final compressedInfo = await ImageCompressionService.getFileInfo(compressedFile);
              print('     ✅ Compressed: ${compressedInfo['formatted']}');
              compressedPackagePhotos.add(compressedFile.path);
            } else {
              print('     ⚠️ Compression failed, using original');
              compressedPackagePhotos.add(originalFile.path);
            }
          } catch (e) {
            print('     ❌ Error: $e, using original');
            compressedPackagePhotos.add(_packagePhotos[i]);
          }
        }
      }
      
      // 1.2 Compress Store Photos
      final compressedStorePhotos = <String>[];
      if (_storePhotos.isNotEmpty) {
        print('   🏪 Compressing ${_storePhotos.length} store photos...');
        for (int i = 0; i < _storePhotos.length; i++) {
          setState(() {
            _currentPhotoIndex = _packagePhotos.length + i + 1;
            _compressionStatus = 'กำลังบีบอัดรูปร้านที่ ${i + 1}/${_storePhotos.length}...';
          });
          
          try {
            final originalFile = File(_storePhotos[i]);
            final originalInfo = await ImageCompressionService.getFileInfo(originalFile);
            print('     🏪 Store photo ${i + 1}: ${originalInfo['formatted']}');
            
            final compressedFile = await ImageCompressionService.compressForUpload(originalFile)
                .timeout(Duration(seconds: 10));
            
            if (compressedFile != null) {
              final compressedInfo = await ImageCompressionService.getFileInfo(compressedFile);
              print('     ✅ Compressed: ${compressedInfo['formatted']}');
              compressedStorePhotos.add(compressedFile.path);
            } else {
              print('     ⚠️ Compression failed, using original');
              compressedStorePhotos.add(originalFile.path);
            }
          } catch (e) {
            print('     ❌ Error: $e, using original');
            compressedStorePhotos.add(_storePhotos[i]);
          }
        }
      }

      setState(() {
        _isCompressing = false;
      });
      
      print('✅ Photo compression complete:');
      print('   📦 Package photos: ${compressedPackagePhotos.length}');
      print('   🏪 Store photos: ${compressedStorePhotos.length}');

      // 🖊️ Step 2: Compress ลายเซ็น (ถ้ามี) และรวมรูปทั้งหมด
      print('🖊️ Step 2: Processing signature...');
      String? compressedSignaturePath;
      if (_signatureData != null) {
        try {
          setState(() {
            _compressionStatus = 'กำลังบีบอัดลายเซ็น...';
          });
          
          // บีบอัดลายเซ็น
          final compressedSignature = await ImageCompressionService.compressBytes(
            _signatureData!,
            quality: 85,
            minWidth: 600,
            minHeight: 400,
          ).timeout(Duration(seconds: 5));
          
          if (compressedSignature != null) {
            // บันทึกลายเซ็นที่บีบอัดแล้วเป็นไฟล์ชั่วคราว
            final dir = await getTemporaryDirectory();
            final signatureFile = File(
              '${dir.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png',
            );
            await signatureFile.writeAsBytes(compressedSignature);
            compressedSignaturePath = signatureFile.path;
            print('   - Compressed signature saved successfully');
          } else {
            // ถ้าบีบอัดไม่สำเร็จ ใช้ต้นฉบับ
            final signatureFile = await _saveSignatureToFile().timeout(Duration(seconds: 5));
            if (signatureFile != null) {
              compressedSignaturePath = signatureFile.path;
            }
          }
        } catch (signatureError) {
          print('⚠️ Signature processing failed: $signatureError');
        }
      }

      // ✅ NEW: ดึงข้อมูลเดิมจาก Firebase ก่อน
      print('📥 Step 3: Fetching existing data from Firebase...');
      
      final dateKey = _currentItem.originalDateKey ?? 
          '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
      
      final docRef = FirebaseFirestore.instance
          .collection('Logistics')
          .doc('shipping')
          .collection(widget.member.id)
          .doc(dateKey)
          .collection(_currentItem.routeCode)
          .doc(_currentItem.id);
      
      DocumentSnapshot? existingDoc;
      try {
        existingDoc = await docRef.get().timeout(Duration(seconds: 5));
      } catch (e) {
        print('⚠️ Could not fetch existing document: $e');
        existingDoc = null;
      }
      
      // ✅ รวมรูปเดิมกับรูปใหม่ และ รวม scannedShipments
      List<String> mergedPhotos = [];
      List<String> mergedScannedShipments = [];
      
      if (existingDoc != null && existingDoc.exists) {
        final existingData = existingDoc.data() as Map<String, dynamic>;
        
        // ✅ รวมรูปภาพเดิมกับรูปใหม่
        final existingPhotos = List<String>.from(existingData['deliveryPhotos'] ?? []);
        
        print('📦 Existing photos found: ${existingPhotos.length}');
        print('   - Existing: ${existingPhotos.join(", ")}');
        
        // รวมรูปโดยไม่ให้ซ้ำ
        final newPhotos = <String>[
          ...compressedPackagePhotos,
          ...compressedStorePhotos,
          if (compressedSignaturePath != null) compressedSignaturePath,
        ];
        
        final allPhotos = <String>{...existingPhotos, ...newPhotos};
        mergedPhotos = allPhotos.toList();
        
        print('✅ Photos merged:');
        print('   - New photos: ${newPhotos.length}');
        print('   - Merged total: ${mergedPhotos.length}');
        
        // ✅ รวม scannedShipments เดิมกับใหม่
        final existingShipments = List<String>.from(existingData['scannedShipments'] ?? []);
        final currentShipments = _scannedShipments.entries
            .where((entry) => entry.value)
            .map((entry) => entry.key)
            .toList();
        
        // ใช้ Set เพื่อไม่ให้ซ้ำ
        final allShipments = <String>{...existingShipments, ...currentShipments};
        mergedScannedShipments = allShipments.toList();
        
        print('✅ Scanned shipments merged:');
        print('   - Existing shipments: ${existingShipments.length}');
        print('   - Current scanned: ${currentShipments.length}');
        print('   - Merged total: ${mergedScannedShipments.length}');
      } else {
        // ถ้ายังไม่มีข้อมูล ใช้ข้อมูลใหม่
        mergedPhotos = [
          ...compressedPackagePhotos,
          ...compressedStorePhotos,
          if (compressedSignaturePath != null) compressedSignaturePath,
        ];
        
        mergedScannedShipments = _scannedShipments.entries
            .where((entry) => entry.value)
            .map((entry) => entry.key)
            .toList();
        
        print('📦 Creating new document with ${mergedPhotos.length} photos');
        print('📦 Creating new document with ${mergedScannedShipments.length} scanned shipments');
      }

      print('📝 Step 4: Creating updated item with merged data...');
      print('   - Current item ID: ${_currentItem.id}');
      print('   - Current item memCode: ${_currentItem.memCode}');
      print('   - Delivery note: "${_noteController.text.trim()}"');
      print('   - Merged photos count: ${mergedPhotos.length}');
      print('     * Package: ${compressedPackagePhotos.length}');
      print('     * Store: ${compressedStorePhotos.length}');
      print('     * Signature: ${compressedSignaturePath != null ? 1 : 0}');
      print('   - Merged scanned shipments: ${mergedScannedShipments.length}');

      // ✅ สร้าง Map สำหรับ scannedShipments ที่รวมแล้ว
      final mergedScannedShipmentsMap = <String, bool>{};
      for (final shipment in mergedScannedShipments) {
        mergedScannedShipmentsMap[shipment] = true;
      }

      final updatedItem = _currentItem.copyWith(
        deliveryNote: _noteController.text.trim(),
        deliveryPhotos: mergedPhotos,  // ✅ ใช้รูปที่รวมแล้ว
        scannedShipments: mergedScannedShipmentsMap,  // ✅ ใช้ shipments ที่รวมแล้ว
        status: 'delivered',
        updatedAt: DateTime.now(),  // ✅ อัปเดตเวลา
      );

      print('   - Updated item created successfully');
      print('   - Updated status: ${updatedItem.status}');
      print('   - Updated photos count: ${updatedItem.deliveryPhotos.length}');

      // บันทึกลง Firebase
      print('📝 Step 4: Saving to Firebase...');
      print('   - Updated item data:');
      print('     * memCode: ${updatedItem.memCode}');
      print('     * memName: ${updatedItem.memName}');
      print('     * status: ${updatedItem.status}');
      print('     * deliveryNote: ${updatedItem.deliveryNote}');
      print(
        '     * deliveryPhotos count: ${updatedItem.deliveryPhotos.length}',
      );
      print('     * dataType: ${updatedItem.dataType}');

      print('     * originalDateKey: ${updatedItem.originalDateKey}');

      final success = await _shippingService
          .updateShippingItem(updatedItem, originalDateKey: updatedItem.originalDateKey)
          .timeout(Duration(seconds: 15));

      print('📝 Firebase operation result: $success');

      if (success && mounted) {
        print('✅ Firebase save successful');

        // 🎯 บันทึก Timeline Event สำหรับการจัดส่งสำเร็จ
        print('📝 Step 5: Recording timeline event...');
        print('   - Member: ${widget.member.toString()}');
        print('   - Note: "${_noteController.text.trim()}"');
        print('   - Photo paths count: ${mergedPhotos.length}');
        print('   - Has signature: ${_signatureData != null}');

        try {
          await _timelineService
              .recordDeliveryEvent(
                shippingItem: updatedItem,
                member: widget.member,
                note: _noteController.text.trim().isEmpty
                    ? null
                    : _noteController.text.trim(),
                photoPaths: mergedPhotos.isNotEmpty ? mergedPhotos : null,
                signatureData: _signatureData,
              )
              .timeout(Duration(seconds: 10));
          print('✅ Timeline delivery event recorded successfully');
        } catch (timelineError) {
          print('⚠️ Timeline recording failed:');
          print('   - Error: $timelineError');
          print('   - Type: ${timelineError.runtimeType}');
          // Continue anyway - main data is saved
        }

        // ✅ ส่งข้อมูลไปยัง API (ถ้ามีข้อมูลที่สแกนแล้ว)
        final scannedShipmentsList = _scannedShipments.entries
            .where((entry) => entry.value)
            .map((entry) => entry.key)
            .toList();
        
        if (scannedShipmentsList.isNotEmpty) {
          print('📡 Sending delivery data to API...');
          print('   - Scanned shipments: ${scannedShipmentsList.length}');
          print('   - Route: ${updatedItem.routeCode}');
          print('   - Package photos: ${compressedPackagePhotos.length}');
          print('   - Store photos: ${compressedStorePhotos.length}');
          
          try {
            await _sendDeliveryToAPI(
              userId: widget.member.id,
              routeCode: updatedItem.routeCode,
              position: gpsPosition,
              memCode: updatedItem.memCode,
              scannedShipments: scannedShipmentsList,
              packagePhotosPaths: compressedPackagePhotos,
              storePhotosPaths: compressedStorePhotos,
              signatureData: _signatureData,
            );
            print('✅ API call successful for delivery');
          } catch (apiError) {
            print('⚠️ API call failed (non-blocking): $apiError');
            // ไม่บล็อกการทำงาน เพราะข้อมูลหลักบันทึกใน Firebase แล้ว
          }
        } else {
          print('📡 No scanned shipments to send to API');
        }
        
        print('🎉 All save operations completed successfully');
        
        // ล้างไฟล์ temp ที่บีบอัดไว้
        await ImageCompressionService.clearTempCompressedFiles();
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ บันทึกข้อมูลการจัดส่งสำเร็จ'),
            backgroundColor: Colors.green,
          ),
        );

        // ล้าง TextField
        _scannerController.clear();

        // กลับไปหน้าก่อนหน้า
        Navigator.of(context).pop(true);
      } else {
        print('❌ Firebase save operation returned false');
        throw Exception(
          'การบันทึกข้อมูลไม่สำเร็จ - ShippingService.updateShippingItem() returned false',
        );
      }
    } on TimeoutException catch (e) {
      print('🕐 Timeout Error Details:');
      print('   - Error: $e');
      print('   - Stack trace: ${StackTrace.current}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '❌ หมดเวลาการเชื่อมต่อ กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ต',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } on Exception catch (e) {
      print('❌ Exception Error Details:');
      print('   - Type: ${e.runtimeType}');
      print('   - Message: $e');
      print('   - Stack trace: ${StackTrace.current}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      print('❌ Unexpected Error Details:');
      print('   - Type: ${e.runtimeType}');
      print('   - Error: $e');
      print('   - Stack trace: ${StackTrace.current}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ เกิดข้อผิดพลาดที่ไม่คาดคิด: $e'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } finally {
      print('🏁 Save process completed');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isCompressing = false;
          _compressionStatus = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BackgroundGradient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            'รายละเอียดการจัดส่ง',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(color: Colors.white),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: DesignSystem.responsivePadding(context, all: 16),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Store Information Card
                      _buildStoreInfoCard(),

                      context.heightBox(16),

                      // Shipment Numbers Card
                      _buildShipmentNumbersCard(),

                      context.heightBox(16),

                      // Package Photos Section (รูปลัง)
                      _buildPackagePhotosSection(),

                      context.heightBox(16),

                      // Store Photos Section (รูปร้านลูกค้า)
                      _buildStorePhotosSection(),

                      context.heightBox(16),

                      // Signature Section
                      _buildSignatureSection(),

                      context.heightBox(16),

                      // Delivery Note Section
                      _buildDeliveryNoteSection(),

                      context.heightBox(24),

                      // Save Button
                      _buildSaveButton(),
                    ],
                  ),
                ),
              ),
              
              // Compression Progress Overlay
              if (_isCompressing) _buildCompressionProgress(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStoreInfoCard() {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Store Image
              Container(
                width: DesignSystem.responsiveSpacing(context, 80, minSpacing: 64, maxSpacing: 120),
                height: DesignSystem.responsiveSpacing(context, 80, minSpacing: 64, maxSpacing: 120),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                  ),
                  color: Colors.white.withOpacity(0.1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                  ),
                  child: _currentItem.memImg.isNotEmpty
                      ? Image.network(
                          _currentItem.memImg,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Icon(
                              Icons.store,
                              color: Colors.white.withOpacity(0.6),
                              size: DesignSystem.responsiveIconSize(context, 40,
                                  minSize: 28, maxSize: 56),
                            );
                          },
                        )
                      : Icon(
                          Icons.store,
                          color: Colors.white.withOpacity(0.6),
                          size: DesignSystem.responsiveIconSize(context, 40,
                              minSize: 28, maxSize: 56),
                        ),
                ),
              ),

              context.widthBox(16),

              // Store Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _currentItem.memName,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                    ),

                    context.heightBox(4),

                    Container(
                      padding: DesignSystem.responsiveSymmetric(
                        context,
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(
                          DesignSystem.responsiveRadius(context, DesignSystem.radiusSmall),
                        ),
                      ),
                      child: Text(
                        _currentItem.memCode,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),

                    context.heightBox(8),

                    Text(
                      _currentItem.memAddress,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: Colors.white.withOpacity(0.8)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShipmentNumbersCard() {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header ของกล่อง
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    color: Colors.blue,
                    size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                  ),
                  context.widthBox(8),
                  Text(
                    'รายการสแกน',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  context.widthBox(8),
                  // แสดงประเภทข้อมูล
                  Container(
                    padding: DesignSystem.responsiveSymmetric(
                      context,
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _getDataTypeColor().withOpacity(0.2),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                      ),
                      border: Border.all(
                        color: _getDataTypeColor().withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      _getDataTypeLabel(),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: _getDataTypeColor(),
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  // แสดงสถานะความคืบหน้า
                  Container(
                    padding: DesignSystem.responsiveSymmetric(
                      context,
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _isAllShipmentsScanned
                          ? Colors.green.withOpacity(0.2)
                          : Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
                      ),
                      border: Border.all(
                        color: _isAllShipmentsScanned
                            ? Colors.green.withOpacity(0.4)
                            : Colors.orange.withOpacity(0.4),
                      ),
                    ),
                    child: Text(
                      '${_scannedCount}/${_requiredShipments.length}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: _isAllShipmentsScanned
                                ? Colors.green
                                : Colors.orange,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          context.heightBox(16),

          // TextField สำหรับสแกนและพิมพ์ shipment number
          _buildScannerTextField(),

          context.heightBox(16),

          // แสดง shipment numbers ทั้งหมดในรูปแบบเดียว
          _buildShipmentGrid(),

          // แสดงข้อความแจ้งเตือนหากยังสแกนไม่ครบ
          if (!_isAllShipmentsScanned) ...[
            context.heightBox(16),
            Container(
              padding: DesignSystem.responsivePadding(context, all: 14),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.15),
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                ),
                border: Border.all(color: Colors.orange.withOpacity(0.4)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.orange.withOpacity(0.1),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: DesignSystem.responsivePadding(context, all: 6),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(
                        DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                      ),
                    ),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.orange,
                      size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                    ),
                  ),
                  context.widthBox(12),
                  Expanded(
                    child: Text(
                      'กรุณาสแกนรายการให้ครบถ้วนก่อนบันทึกการจัดส่ง',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.orange,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Section สำหรับรูปลัง
  Widget _buildPackagePhotosSection() {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.inventory_2,
                    color: Colors.orange,
                    size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                  ),
                  context.widthBox(8),
                  Text(
                    'รูปลัง',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ],
              ),

              ElevatedButton.icon(
                onPressed: () => _takePicture('package'),
                icon: Icon(Icons.camera_alt,
                    size: DesignSystem.responsiveIconSize(context, 18, minSize: 16, maxSize: 28)),
                label: const Text('ถ่ายรูปลัง'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.withOpacity(0.8),
                  foregroundColor: Colors.white,
                  padding: DesignSystem.responsiveSymmetric(
                    context,
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),

          context.heightBox(12),

          _buildPhotoGrid(_packagePhotos, 'package'),
        ],
      ),
    );
  }

  // Section สำหรับรูปร้านลูกค้า
  Widget _buildStorePhotosSection() {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.store,
                    color: Colors.blue,
                    size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                  ),
                  context.widthBox(8),
                  Text(
                    'รูปร้านลูกค้า',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ],
              ),

              ElevatedButton.icon(
                onPressed: () => _takePicture('store'),
                icon: Icon(Icons.camera_alt,
                    size: DesignSystem.responsiveIconSize(context, 18, minSize: 16, maxSize: 28)),
                label: const Text('ถ่ายรูปร้าน'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.withOpacity(0.8),
                  foregroundColor: Colors.white,
                  padding: DesignSystem.responsiveSymmetric(
                    context,
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),

          context.heightBox(12),

          _buildPhotoGrid(_storePhotos, 'store'),
        ],
      ),
    );
  }

  // สร้าง grid สำหรับแสดงรูปภาพ
  Widget _buildPhotoGrid(List<String> photos, String photoType) {
    if (photos.isEmpty) {
      Color emptyColor = photoType == 'package' ? Colors.orange : Colors.blue;
      IconData emptyIcon = photoType == 'package'
          ? Icons.inventory_2
          : Icons.store;
      String emptyText = photoType == 'package'
          ? 'กดปุ่ม "ถ่ายรูปลัง" เพื่อเพิ่มรูปภาพ'
          : 'กดปุ่ม "ถ่ายรูปร้าน" เพื่อเพิ่มรูปภาพ';

      return Container(
        width: double.infinity,
        height: DesignSystem.responsiveSpacing(context, 100, minSpacing: 80, maxSpacing: 160),
        decoration: BoxDecoration(
          color: emptyColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
          ),
          border: Border.all(color: emptyColor.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              emptyIcon,
              color: emptyColor.withOpacity(0.5),
              size: DesignSystem.responsiveIconSize(context, 32, minSize: 24, maxSize: 48),
            ),
            context.heightBox(8),
            Text(
              emptyText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: emptyColor.withOpacity(0.7),
                  ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: DesignSystem.responsiveGridColumns(
          context,
          mobileColumns: 3,
          tabletColumns: 4,
          desktopColumns: 5,
          desktopLargeColumns: 6,
        ),
        crossAxisSpacing: DesignSystem.responsiveSpacing(context, 8, minSpacing: 6, maxSpacing: 16),
        mainAxisSpacing: DesignSystem.responsiveSpacing(context, 8, minSpacing: 6, maxSpacing: 16),
        childAspectRatio: 1,
      ),
      itemCount: photos.length,
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(
              DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(File(photos[index]), fit: BoxFit.cover),

                // ปุ่มลบ
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: () => _removePhoto(index, photoType),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close,
                        color: Colors.white,
                        size: DesignSystem.responsiveIconSize(context, 18, minSize: 14, maxSize: 28),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Section สำหรับลายเซ็น
  Widget _buildSignatureSection() {
    final hasSignature = _signatureData != null && _signatureData!.isNotEmpty;
    
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.edit,
                    color: Colors.purple,
                    size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 28),
                  ),
                  context.widthBox(8),
                  Text(
                    'ลายเซ็นผู้รับ',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  // แสดงสถานะ
                  if (hasSignature) ...[
                    context.widthBox(8),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle, color: Colors.green, size: 14),
                          SizedBox(width: 4),
                          Text(
                            'เซ็นแล้ว',
                            style: TextStyle(
                              color: Colors.green,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),

              // ปุ่มเซ็นลายเซ็น
              ElevatedButton.icon(
                onPressed: _openSignatureDialog,
                icon: Icon(
                  hasSignature ? Icons.edit : Icons.draw,
                  size: DesignSystem.responsiveIconSize(context, 16, minSize: 14, maxSize: 24),
                ),
                label: Text(hasSignature ? 'เซ็นใหม่' : 'เซ็นลายเซ็น'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: hasSignature 
                      ? Colors.orange.withOpacity(0.8)
                      : Colors.purple.withOpacity(0.8),
                  foregroundColor: Colors.white,
                  padding: DesignSystem.responsiveSymmetric(
                    context,
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),

          context.heightBox(12),

          // แสดง preview ลายเซ็น หรือ placeholder
          if (hasSignature) ...[
            // แสดงลายเซ็นที่บันทึกแล้ว
            Container(
              width: double.infinity,
              height: DesignSystem.responsiveSpacing(context, 150, minSpacing: 120, maxSpacing: 220),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                border: Border.all(color: Colors.green.withOpacity(0.5)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                child: Image.memory(
                  _signatureData!,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ] else ...[
            // Placeholder เมื่อยังไม่มีลายเซ็น
            Container(
              width: double.infinity,
              height: DesignSystem.responsiveSpacing(context, 150, minSpacing: 120, maxSpacing: 220),
              decoration: BoxDecoration(
                color: Colors.purple.withOpacity(0.1),
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                border: Border.all(
                  color: Colors.purple.withOpacity(0.3),
                  style: BorderStyle.solid,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.draw,
                    color: Colors.purple.withOpacity(0.5),
                    size: DesignSystem.responsiveIconSize(context, 48, minSize: 32, maxSize: 72),
                  ),
                  context.heightBox(8),
                  Text(
                    'กดปุ่ม "เซ็นลายเซ็น" เพื่อให้ลูกค้าเซ็นชื่อ',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.purple.withOpacity(0.7),
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  context.heightBox(4),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.withOpacity(0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.warning, color: Colors.red, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'จำเป็นต้องมีลายเซ็น',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // เปิด dialog สำหรับเซ็นลายเซ็น (เหมือนหน้า vehicle schedule)
  Future<void> _openSignatureDialog() async {
    try {
      print('Opening signature dialog...');
      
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
        print('Signature data set successfully: ${_signatureData?.length} bytes');
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ บันทึกลายเซ็นสำเร็จ'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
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

  // บันทึกลายเซ็นเป็นไฟล์ชั่วคราว
  Future<File?> _saveSignatureToFile() async {
    if (_signatureData == null) return null;

    try {
      final directory = Directory.systemTemp;
      final file = File(
        '${directory.path}/signature_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(
        _signatureData!,
      ); // Safe to use ! here because of null check above
      return file;
    } catch (e) {
      print('Error saving signature to file: $e');
      return null;
    }
  }

  Widget _buildDeliveryNoteSection() {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'หมายเหตุการจัดส่ง',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
          ),

          context.heightBox(12),

          TextField(
            controller: _noteController,
            maxLines: 4,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'ระบุหมายเหตุเพิ่มเติม (ถ้ามี)',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
                ),
                borderSide: BorderSide(color: Colors.blue.withOpacity(0.8)),
              ),
              contentPadding: DesignSystem.responsivePadding(context, all: 12),
            ),
          ),
        ],
      ),
    );
  }

  // Widget แสดง Compression Progress
  Widget _buildCompressionProgress() {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Container(
          margin: DesignSystem.responsivePadding(context, all: 32),
          padding: DesignSystem.responsivePadding(context, all: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(
              DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Icon(
                Icons.compress,
                size: DesignSystem.responsiveIconSize(context, 64, minSize: 40, maxSize: 96),
                color: Colors.blue,
              ),
              context.heightBox(16),
              
              // Title
              Text(
                '🖼️ กำลังบีบอัดรูปภาพ',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
              ),
              context.heightBox(8),
              
              // Status
              Text(
                _compressionStatus,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              context.heightBox(16),
              
              // Progress Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  DesignSystem.responsiveRadius(context, DesignSystem.radiusLarge),
                ),
                child: LinearProgressIndicator(
                  value: _totalPhotosToCompress > 0
                      ? _currentPhotoIndex / _totalPhotosToCompress
                      : 0,
                  minHeight: DesignSystem.responsiveSpacing(context, 8, minSpacing: 6, maxSpacing: 12),
                  backgroundColor: Colors.grey[300],
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                ),
              ),
              context.heightBox(8),
              
              // Counter
              Text(
                '$_currentPhotoIndex / $_totalPhotosToCompress',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
              ),
              context.heightBox(8),
              
              // Info text
              Text(
                'กำลังลดขนาดรูปภาพเพื่อประหยัดเวลา Upload\nรูปภาพจะยังคงคุณภาพที่ชัดเจน',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey[500],
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    // ✅ ตรวจสอบเงื่อนไขทั้งหมด (ต้องมีรูปทั้ง 2 ประเภท)
    final hasAllRequirements = _isAllShipmentsScanned && 
        _packagePhotos.isNotEmpty && 
        _storePhotos.isNotEmpty && 
        _signatureData != null;
    
    final buttonText = hasAllRequirements
        ? 'บันทึกการจัดส่ง'
        : 'กรุณากรอกข้อมูลให้ครบ';

    final buttonColor = hasAllRequirements
        ? Colors.blue.withOpacity(0.8)
        : Colors.grey.withOpacity(0.6);

    return Container(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: (_isLoading || !hasAllRequirements)
            ? null
            : () {
                print('🔘 Save button pressed');
                print('   - isLoading: $_isLoading');
                print('   - isAllShipmentsScanned: $_isAllShipmentsScanned');
                print('   - scannedCount: $_scannedCount');
                print('   - requiredShipments: ${_requiredShipments.length}');
                print('   - packagePhotos: ${_packagePhotos.length}');
                print('   - storePhotos: ${_storePhotos.length}');
                print('   - hasSignature: ${_signatureData != null}');
                _saveDeliveryInfo();
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: buttonColor,
          foregroundColor: Colors.white,
          padding: DesignSystem.responsiveSymmetric(context, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              DesignSystem.responsiveRadius(context, DesignSystem.radiusXLarge),
            ),
          ),
        ),
        child: _isLoading
            ? const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text('กำลังบันทึก...'),
                ],
              )
            : Text(
                buttonText,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold, color: Colors.white),
              ),
      ),
    );
  }
}
