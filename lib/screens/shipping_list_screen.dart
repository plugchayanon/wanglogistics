import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../models/shipping_item.dart';
import '../models/member.dart';
import '../services/shipping_service.dart';
import '../services/vehicle_selection_service.dart';
import '../widgets/shipping/smart_grouping_shipping_widget.dart';
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../utils/data_cache.dart';
import '../utils/design_system.dart';

class ShippingListScreen extends StatefulWidget {
  final Member member;

  const ShippingListScreen({
    super.key,
    required this.member,
  });

  @override
  State<ShippingListScreen> createState() => _ShippingListScreenState();
}

class _ShippingListScreenState extends State<ShippingListScreen> {
  final ShippingService _shippingService = ShippingService();
  final TextEditingController _searchController = TextEditingController();
  
  List<ShippingItem> _shippingItems = [];
  List<ShippingItem> _filteredItems = [];
  bool _isLoading = true;
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    
    // เพิ่ม listener สำหรับการเปลี่ยนแปลงของ VehicleSelectionService
    VehicleSelectionService.addChangeListener(_onSelectionChanged);
    
    _loadShippingItems();
  }

  @override
  void dispose() {
    // ลบ listener
    VehicleSelectionService.removeChangeListener(_onSelectionChanged);
    
    _searchController.dispose();
    super.dispose();
  }

  // จัดการเมื่อมีการเปลี่ยนแปลงจาก VehicleSelectionService
  void _onSelectionChanged() {
    if (mounted) {
      print('🔄 VehicleSelection changed - refreshing Shipping data...');
      
      // ล้าง cache และรีเฟรชข้อมูล
      _loadShippingItems(forceRefresh: true);
      
      // แสดง notification ให้ผู้ใช้ทราบ
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ อัปเดตข้อมูลเส้นทางการจัดส่งแล้ว'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _loadShippingItems({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _statusMessage = forceRefresh 
          ? 'กำลังรีเฟรชข้อมูล...' 
          : 'กำลังโหลดข้อมูลการจัดส่ง...';
    });

    try {
      print('🚀 ShippingListScreen: Starting to load data for user ${widget.member.id}');
      
      // ล้าง cache ถ้าต้องการ force refresh
      if (forceRefresh) {
        final now = DateTime.now();
        final dateKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final cacheKey = 'shipping_${widget.member.id}_$dateKey';
        DataCache.invalidateShippingCache(cacheKey);
        print('🗑️ Cache invalidated for force refresh');
      }
      
      final items = await _shippingService.getRecentShippingItems(widget.member.id);
      print('📦 ShippingListScreen: Received ${items.length} items from service');
      
      // ✅ กรองรายการที่ status = 'transferred' ออก (งานที่โอนไปแล้ว)
      final filteredTransferred = items.where((item) => 
        item.status != 'transferred'
      ).toList();
      
      print('🔍 Filtered out ${items.length - filteredTransferred.length} transferred items');
      
      if (mounted) {
        setState(() {
          _shippingItems = filteredTransferred;  // ✅ ใช้ข้อมูลที่กรองแล้ว
          _filteredItems = filteredTransferred;
          _statusMessage = filteredTransferred.isEmpty 
              ? 'ไม่พบรายการที่ยังไม่จัดส่งสำเร็จ (3 วันล่าสุด)' 
              : 'พบ ${filteredTransferred.length} รายการที่ยังไม่จัดส่งสำเร็จ';
        });
        
        print('✅ ShippingListScreen: UI updated with ${filteredTransferred.length} items (excluded transferred)');
        
        // แสดง Snackbar เมื่อ force refresh สำเร็จ
        if (forceRefresh) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ รีเฟรชข้อมูลสำเร็จ (${filteredTransferred.length} รายการ)'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
        
        // Debug: แสดงรายละเอียดของข้อมูลที่ได้
        for (final item in filteredTransferred) {
          print('📋 Item in UI: ${item.memCode} - ${item.memName}');
          print('   - Status: ${item.status}');
          print('   - Shipments: ${item.shipmentNumbers.length}');
          print('   - Delivery Photos: ${item.deliveryPhotos.length}');
          print('   - Delivery Note: "${item.deliveryNote}"');
        }
      }
    } catch (e) {
      print('❌ ShippingListScreen: Error loading items: $e');
      if (mounted) {
        setState(() {
          _statusMessage = 'เกิดข้อผิดพลาด: $e';
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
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

  void _searchItems(String query) {
    setState(() {
      if (query.trim().isEmpty) {
        _filteredItems = _shippingItems;
      } else {
        _filteredItems = _shippingItems.where((item) {
          final searchText = query.toLowerCase();
          return item.memCode.toLowerCase().contains(searchText) ||
                 item.memName.toLowerCase().contains(searchText) ||
                 item.memAddress.toLowerCase().contains(searchText) ||
                 item.shipmentNumbers.any((shipment) => 
                     shipment.toLowerCase().contains(searchText));
        }).toList();
      }
    });
  }

  Future<void> _openQRScanner() async {
    try {
      final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (context) => _QRScannerScreen(),
        ),
      );

      if (result != null && result.isNotEmpty) {
        // ใส่ผลลัพธ์การสแกนลงในช่องค้นหาและค้นหาทันที
        _searchController.text = result;
        _searchItems(result);
        
        // แสดง Snackbar เพื่อแจ้งผลการสแกน
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('สแกนสำเร็จ: $result'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ QR Scanner Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการสแกน QR Code'),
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
      child: SingleChildScrollView(
        padding: DesignSystem.responsivePadding(context, all: 16),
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
                  SizedBox(width: DesignSystem.responsiveSpacing(context, 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'รายการจัดส่ง',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        DesignSystemExtension(context).heightBox(4),
                        Text(
                          _statusMessage,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _loadShippingItems(forceRefresh: true),
                    icon: Icon(
                      Icons.refresh,
                      color: Colors.white.withOpacity(0.8),
                    ),
                    tooltip: 'รีเฟรชข้อมูล',
                  ),
                ],
              ),
            ),

            DesignSystemExtension(context).heightBox(16),

            // Search Bar
            GlassContainer(
              child: TextField(
                controller: _searchController,
                onChanged: _searchItems,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: DesignSystem.responsiveFontSize(context, 16, minSize: 14, maxSize: 20),
                ),
                decoration: InputDecoration(
                  hintText: 'ค้นหาร้าน, รหัสร้าน, หรือ Shipment Number',
                  hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
                  prefixIcon: Icon(
                    Icons.search,
                    color: Colors.white.withOpacity(0.8),
                    size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 26),
                  ),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // QR Scanner Button
                      IconButton(
                        icon: Icon(
                          Icons.qr_code_scanner,
                          color: Colors.white.withOpacity(0.8),
                          size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 26),
                        ),
                        onPressed: _openQRScanner,
                        tooltip: 'สแกน QR Code',
                      ),
                      // Clear Button
                      if (_searchController.text.isNotEmpty)
                        IconButton(
                          icon: Icon(
                            Icons.clear,
                            color: Colors.white.withOpacity(0.8),
                            size: DesignSystem.responsiveIconSize(context, 20, minSize: 16, maxSize: 26),
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _searchItems('');
                          },
                          tooltip: 'ล้างการค้นหา',
                        ),
                    ],
                  ),
                  border: InputBorder.none,
                  contentPadding: DesignSystem.responsivePadding(context, horizontal: 16, vertical: 12),
                ),
              ),
            ),

            DesignSystemExtension(context).heightBox(16),

            // Content Area
            SizedBox(
              height: MediaQuery.of(context).size.height - 280, // ปรับความสูงให้เหมาะสม
              child: _isLoading
                  ? _buildLoadingWidget()
                  : _filteredItems.isEmpty
                      ? _buildEmptyWidget()
                      : _buildShippingList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingWidget() {
    return GlassContainer(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
            DesignSystemExtension(context).heightBox(16),
            Text(
              'กำลังโหลดข้อมูลการจัดส่ง...',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyWidget() {
    return GlassContainer(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: DesignSystem.responsiveIconSize(context, 80, minSize: 56, maxSize: 120),
              color: Colors.white.withOpacity(0.5),
            ),
            DesignSystemExtension(context).heightBox(16),
            Text(
              _searchController.text.isNotEmpty 
                  ? 'ไม่พบผลการค้นหา'
                  : 'ไม่มีรายการที่ยังไม่จัดส่งสำเร็จ',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: Colors.white.withOpacity(0.8)),
            ),
            DesignSystemExtension(context).heightBox(8),
            Text(
              _searchController.text.isNotEmpty
                  ? 'ลองค้นหาด้วยคำค้นอื่น'
                  : 'แสดงเฉพาะรายการ 3 วันล่าสุดที่ยังไม่จัดส่งสำเร็จ\nรายการที่จัดส่งสำเร็จแล้วจะถูกซ่อนอัตโนมัติ',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.white.withOpacity(0.6),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShippingList() {
    // ✅ ใช้ Smart Grouping Widget แทน ListView ปกติ
    return SmartGroupingShippingWidget(
      shippingItems: _filteredItems,
      member: widget.member,
      onRefresh: () => _loadShippingItems(forceRefresh: true),
    );
  }
}

class _QRScannerScreen extends StatefulWidget {
  @override
  State<_QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<_QRScannerScreen> {
  MobileScannerController cameraController = MobileScannerController();
  bool _isDetecting = false;

  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isDetecting) return;
    
    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      _isDetecting = true;
      final String code = barcodes.first.rawValue ?? '';
      
      if (code.isNotEmpty) {
        Navigator.pop(context, code);
      } else {
        _isDetecting = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('สแกน QR Code'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(
              cameraController.torchEnabled ? Icons.flash_on : Icons.flash_off,
            ),
            onPressed: () => cameraController.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.flip_camera_ios),
            onPressed: () => cameraController.switchCamera(),
          ),
        ],
      ),
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera Preview
          MobileScanner(
            controller: cameraController,
            onDetect: _onDetect,
          ),
          
          // Overlay with scanning frame
          Container(
            decoration: ShapeDecoration(
              shape: QrScannerOverlayShape(
                borderColor: Colors.white,
                borderRadius: 16,
                borderLength: 40,
                borderWidth: 4,
                cutOutSize: 250,
              ),
            ),
          ),
          
          // Instructions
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
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'วางรหัส QR Code ภายในกรอบสี่เหลี่ยม',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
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

// QR Scanner Overlay Shape
class QrScannerOverlayShape extends ShapeBorder {
  final Color borderColor;
  final double borderWidth;
  final Color overlayColor;
  final double borderRadius;
  final double borderLength;
  final double cutOutSize;

  const QrScannerOverlayShape({
    this.borderColor = Colors.white,
    this.borderWidth = 3.0,
    this.overlayColor = const Color.fromRGBO(0, 0, 0, 0.6),
    this.borderRadius = 0,
    this.borderLength = 40,
    this.cutOutSize = 250,
  });

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(10);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(getOuterPath(rect), Offset.zero);
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final width = rect.width;
    final height = rect.height;
    final cutOutWidth = cutOutSize < width ? cutOutSize : width - borderWidth;
    final cutOutHeight = cutOutSize < height ? cutOutSize : height - borderWidth;

    final cutOutRect = Rect.fromLTWH(
      rect.left + (width - cutOutWidth) / 2,
      rect.top + (height - cutOutHeight) / 2,
      cutOutWidth,
      cutOutHeight,
    );

    final cutOutRRect = RRect.fromRectAndRadius(
      cutOutRect,
      Radius.circular(borderRadius),
    );

    return Path.combine(
      PathOperation.difference,
      Path()..addRect(rect),
      Path()..addRRect(cutOutRRect),
    );
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final Paint paint = Paint()
      ..color = overlayColor
      ..style = PaintingStyle.fill;

    canvas.drawPath(getOuterPath(rect), paint);

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    final width = rect.width;
    final height = rect.height;
    final cutOutWidth = cutOutSize < width ? cutOutSize : width - borderWidth;
    final cutOutHeight = cutOutSize < height ? cutOutSize : height - borderWidth;

    final cutOutRect = Rect.fromLTWH(
      rect.left + (width - cutOutWidth) / 2,
      rect.top + (height - cutOutHeight) / 2,
      cutOutWidth,
      cutOutHeight,
    );

    // Draw corner borders
    final cornerLength = borderLength;
    
    // Top Left
    canvas.drawPath(
      Path()
        ..moveTo(cutOutRect.left - borderWidth / 2, cutOutRect.top + cornerLength)
        ..lineTo(cutOutRect.left - borderWidth / 2, cutOutRect.top + borderRadius)
        ..quadraticBezierTo(cutOutRect.left - borderWidth / 2, cutOutRect.top - borderWidth / 2, cutOutRect.left + borderRadius, cutOutRect.top - borderWidth / 2)
        ..lineTo(cutOutRect.left + cornerLength, cutOutRect.top - borderWidth / 2),
      borderPaint,
    );

    // Top Right
    canvas.drawPath(
      Path()
        ..moveTo(cutOutRect.right - cornerLength, cutOutRect.top - borderWidth / 2)
        ..lineTo(cutOutRect.right - borderRadius, cutOutRect.top - borderWidth / 2)
        ..quadraticBezierTo(cutOutRect.right + borderWidth / 2, cutOutRect.top - borderWidth / 2, cutOutRect.right + borderWidth / 2, cutOutRect.top + borderRadius)
        ..lineTo(cutOutRect.right + borderWidth / 2, cutOutRect.top + cornerLength),
      borderPaint,
    );

    // Bottom Right
    canvas.drawPath(
      Path()
        ..moveTo(cutOutRect.right + borderWidth / 2, cutOutRect.bottom - cornerLength)
        ..lineTo(cutOutRect.right + borderWidth / 2, cutOutRect.bottom - borderRadius)
        ..quadraticBezierTo(cutOutRect.right + borderWidth / 2, cutOutRect.bottom + borderWidth / 2, cutOutRect.right - borderRadius, cutOutRect.bottom + borderWidth / 2)
        ..lineTo(cutOutRect.right - cornerLength, cutOutRect.bottom + borderWidth / 2),
      borderPaint,
    );

    // Bottom Left
    canvas.drawPath(
      Path()
        ..moveTo(cutOutRect.left + cornerLength, cutOutRect.bottom + borderWidth / 2)
        ..lineTo(cutOutRect.left + borderRadius, cutOutRect.bottom + borderWidth / 2)
        ..quadraticBezierTo(cutOutRect.left - borderWidth / 2, cutOutRect.bottom + borderWidth / 2, cutOutRect.left - borderWidth / 2, cutOutRect.bottom - borderRadius)
        ..lineTo(cutOutRect.left - borderWidth / 2, cutOutRect.bottom - cornerLength),
      borderPaint,
    );
  }

  @override
  ShapeBorder scale(double t) => QrScannerOverlayShape(
        borderColor: borderColor,
        borderWidth: borderWidth,
        overlayColor: overlayColor,
      );
}