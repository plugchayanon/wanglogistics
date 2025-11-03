import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/member.dart';
import '../../models/qc_item.dart';
import '../../services/qc_service.dart';
import '../../services/vehicle_selection_service.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../utils/design_system.dart';

/// หน้าแสดงรายการ QC ที่รอดำเนินการ
class QcTabScreen extends StatefulWidget {
  final Member member;

  const QcTabScreen({super.key, required this.member});

  @override
  State<QcTabScreen> createState() => _QcTabScreenState();
}

class _QcTabScreenState extends State<QcTabScreen> {
  final QcService _qcService = QcService();
  List<QcItem> _qcItems = [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _selectedRoute;
  List<String> _subRoutes = []; // เก็บเส้นทางรองทั้ง 3
  
  // เก็บสถานะการ expand ของแต่ละ item
  final Set<String> _expandedItems = {};

  @override
  void initState() {
    super.initState();
    
    // เพิ่ม listener สำหรับการเปลี่ยนแปลงของ VehicleSelectionService
    VehicleSelectionService.addChangeListener(_onSelectionChanged);
    
    _loadRouteAndFetchData();
  }

  @override
  void dispose() {
    // ลบ listener เมื่อออกจากหน้า
    VehicleSelectionService.removeChangeListener(_onSelectionChanged);
    super.dispose();
  }

  // จัดการเมื่อมีการเปลี่ยนแปลงจาก VehicleSelectionService
  void _onSelectionChanged() {
    if (mounted) {
      print('🔄 VehicleSelection changed - refreshing QC tab data...');
      
      // ล้าง cache และรีเฟรชข้อมูล
      _qcService.clearCache();
      _loadRouteAndFetchData();
      
      // แสดง notification ให้ผู้ใช้ทราบ
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ อัปเดตข้อมูลเส้นทาง QC แล้ว'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  /// โหลดเส้นทางจาก Firebase และดึงข้อมูล
  Future<void> _loadRouteAndFetchData() async {
    try {
      print('QcTabScreen: Loading route from Firebase for user: ${widget.member.id}');
      
      // ดึงข้อมูลจาก Firebase
      final doc = await FirebaseFirestore.instance
          .collection('vehicle_selections')
          .doc(widget.member.id)
          .get();

      if (!doc.exists) {
        print('QcTabScreen: No vehicle selection found for user');
        if (mounted) {
          setState(() {
            _errorMessage = 'กรุณาเลือกเส้นทางจากหน้าเลือกรถ';
          });
        }
        return;
      }

      final data = doc.data();
      if (data == null) {
        print('QcTabScreen: Vehicle selection data is null');
        if (mounted) {
          setState(() {
            _errorMessage = 'กรุณาเลือกเส้นทางจากหน้าเลือกรถ';
          });
        }
        return;
      }

      final mainRoute = data['routeCode'] as String?;
      final subRoute1 = data['subRoute1'] as String?;
      final subRoute2 = data['subRoute2'] as String?;
      final subRoute3 = data['subRoute3'] as String?;

      // เก็บเส้นทางรองที่ไม่เป็น null และไม่ว่าง
      final subRoutes = <String>[];
      if (subRoute1 != null && subRoute1.isNotEmpty) subRoutes.add(subRoute1);
      if (subRoute2 != null && subRoute2.isNotEmpty) subRoutes.add(subRoute2);
      if (subRoute3 != null && subRoute3.isNotEmpty) subRoutes.add(subRoute3);

      if (mounted) {
        setState(() {
          _selectedRoute = mainRoute;
          _subRoutes = subRoutes;
        });
      }

      print('QcTabScreen: Main route: $mainRoute, Sub routes: ${subRoutes.join(", ")}, Total sub routes: ${subRoutes.length}');

      // ดึงข้อมูลจากเส้นทางหลัก
      if (mainRoute != null && mainRoute.isNotEmpty) {
        await _fetchQcData(mainRoute);
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'กรุณาเลือกเส้นทางจากหน้าเลือกรถ';
          });
        }
      }
    } catch (e) {
      print('QcTabScreen: Error loading route: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'ไม่สามารถโหลดข้อมูลเส้นทางได้';
        });
      }
    }
  }

  /// ดึงข้อมูล QC จาก API
  Future<void> _fetchQcData(String route, {bool forceRefresh = false}) async {
    if (_isLoading) return;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      print('QcTabScreen: Fetching QC data for main route: $route (forceRefresh: $forceRefresh)');
      
      final items = await _qcService.fetchQcItems(
        route: route,
        forceRefresh: forceRefresh,
      );

      print('QcTabScreen: Received ${items.length} items from main route');

      // รวมข้อมูลจากเส้นทางรองทั้ง 3 (ถ้ามี)
      for (int i = 0; i < _subRoutes.length; i++) {
        final subRoute = _subRoutes[i];
        if (subRoute.isEmpty || subRoute == route) continue;
        
        try {
          print('QcTabScreen: Fetching QC data for sub route ${i + 1}: $subRoute');
          
          final subRouteItems = await _qcService.fetchQcItems(
            route: subRoute,
            forceRefresh: forceRefresh,
          );
          
          items.addAll(subRouteItems);
          print('QcTabScreen: Added ${subRouteItems.length} items from sub route ${i + 1}. Total: ${items.length}');
        } catch (e) {
          print('QcTabScreen: Error fetching sub route ${i + 1} data: $e');
          // ไม่ throw error เพราะมีข้อมูลหลักอยู่แล้ว
        }
      }

      print('QcTabScreen: Total QC items: ${items.length}');

      if (mounted) {
        setState(() {
          _qcItems = items;
          _isLoading = false;
        });
        print('QcTabScreen: UI updated with ${items.length} items');
      }
    } catch (e) {
      print('QcTabScreen: Error fetching QC data: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
        print('QcTabScreen: Error message set: $_errorMessage');
      }
    }
  }

  /// Refresh ข้อมูล (เรียกจาก pull-to-refresh)
  Future<void> _onRefresh() async {
    if (_selectedRoute != null && _selectedRoute!.isNotEmpty) {
      await _fetchQcData(_selectedRoute!, forceRefresh: true);
    }
  }

  /// Toggle การ expand/collapse ของ item
  void _toggleExpanded(String memCode) {
    if (mounted) {
      setState(() {
        if (_expandedItems.contains(memCode)) {
          _expandedItems.remove(memCode);
        } else {
          _expandedItems.add(memCode);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BackgroundGradient(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _buildBody(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: DesignSystem.responsivePadding(context, all: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.assignment_outlined,
                color: Colors.orange,
                size: DesignSystem.responsiveIconSize(context, 28),
              ),
              SizedBox(width: DesignSystem.responsiveSpacing(context, 12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'รายการรอ QC',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_selectedRoute != null)
                      Text(
                        'เส้นทาง: $_selectedRoute${_subRoutes.isNotEmpty ? ' + ${_subRoutes.join(", ")}' : ''}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
              ),
              if (!_isLoading)
                IconButton(
                  icon: Icon(
                    Icons.refresh,
                    color: Colors.white,
                    size: DesignSystem.responsiveIconSize(context, 24),
                  ),
                  onPressed: _onRefresh,
                ),
            ],
          ),
          if (_qcItems.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: DesignSystem.responsiveSpacing(context, 8)),
              child: Text(
                'ทั้งหมด ${_qcItems.length} รายการ (${_qcItems.fold(0, (sum, item) => sum + item.soAmount)} SO)',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    // แสดง Loading
    if (_isLoading && _qcItems.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
        ),
      );
    }

    // แสดง Error
    if (_errorMessage != null && _qcItems.isEmpty) {
      return Center(
        child: Padding(
          padding: DesignSystem.responsivePadding(context, all: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: DesignSystem.responsiveIconSize(context, 64),
                color: Colors.orange,
              ),
              SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.white,
                ),
              ),
              SizedBox(height: DesignSystem.responsiveSpacing(context, 24)),
              ElevatedButton.icon(
                onPressed: _onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('ลองใหม่'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: DesignSystem.responsiveSymmetric(
                    context,
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // แสดงข้อความเมื่อไม่มีข้อมูล
    if (_qcItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: DesignSystem.responsiveIconSize(context, 64),
              color: Colors.green[300],
            ),
            SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
            Text(
              'ไม่มีรายการรอ QC',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
            Text(
              'ไม่มีรายการที่ต้องตรวจสอบในขณะนี้',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white70,
              ),
            ),
          ],
        ),
      );
    }

    // แสดงรายการ QC
    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: Colors.orange,
      child: ListView.builder(
        padding: DesignSystem.responsiveSymmetric(context, horizontal: 16, vertical: 8),
        itemCount: _qcItems.length,
        itemBuilder: (context, index) {
          final item = _qcItems[index];
          final isExpanded = _expandedItems.contains(item.memCode);
          return _buildQcItemCard(item, isExpanded);
        },
      ),
    );
  }

  Widget _buildQcItemCard(QcItem item, bool isExpanded) {
    return Padding(
      padding: EdgeInsets.only(bottom: DesignSystem.responsiveSpacing(context, 12)),
      child: GlassContainer(
        child: InkWell(
          onTap: () => _toggleExpanded(item.memCode),
          borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 12)),
          child: Padding(
            padding: DesignSystem.responsivePadding(context, all: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header ของ Card
                Row(
                  children: [
                    // ไอคอนสถานะ
                    Container(
                      padding: DesignSystem.responsivePadding(context, all: 8),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 8)),
                      ),
                      child: Icon(
                        Icons.assignment_outlined,
                        color: Colors.orange,
                        size: DesignSystem.responsiveIconSize(context, 24),
                      ),
                    ),
                    SizedBox(width: DesignSystem.responsiveSpacing(context, 12)),
                    // ข้อมูลลูกค้า
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: DesignSystem.responsiveSymmetric(
                                  context,
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 4)),
                                  border: Border.all(
                                    color: Colors.blue,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  item.memCode,
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.blue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
                              Container(
                                padding: DesignSystem.responsiveSymmetric(
                                  context,
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 4)),
                                ),
                                child: Text(
                                  '${item.soAmount} SO',
                                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 6)),
                          Text(
                            item.memName,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: isExpanded ? null : 2,
                            overflow: isExpanded ? null : TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    // ปุ่ม Expand/Collapse
                    Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.white70,
                      size: DesignSystem.responsiveIconSize(context, 24),
                    ),
                  ],
                ),
                
                // รายการ SO (แสดงเมื่อ expand)
                if (isExpanded) ...[
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 12)),
                  const Divider(color: Colors.white24, height: 1),
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 12)),
                  Row(
                    children: [
                      Icon(
                        Icons.list_alt,
                        color: Colors.orange,
                        size: DesignSystem.responsiveIconSize(context, 18),
                      ),
                      SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
                      Text(
                        'รายการ SO',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white70,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                  ...item.soList.asMap().entries.map((entry) {
                    final index = entry.key;
                    final soNumber = entry.value;
                    return Padding(
                      padding: EdgeInsets.only(bottom: DesignSystem.responsiveSpacing(context, 6)),
                      child: Row(
                        children: [
                          Container(
                            width: DesignSystem.responsiveSpacing(context, 24),
                            height: DesignSystem.responsiveSpacing(context, 24),
                            decoration: BoxDecoration(
                              color: Colors.orange.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 4)),
                            ),
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
                          Expanded(
                            child: Container(
                              padding: DesignSystem.responsiveSymmetric(
                                context,
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 6)),
                                border: Border.all(
                                  color: Colors.white24,
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                soNumber,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

}
