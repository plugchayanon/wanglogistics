import 'package:flutter/material.dart';
import '../../models/delivery_timeline_item.dart';
import '../../services/delivery_timeline_service.dart';
import '../common/glass_widgets.dart';

class DeliveryTimelineWidget extends StatefulWidget {
  final String? userId;
  final int maxItems;

  const DeliveryTimelineWidget({
    super.key,
    this.userId,
    this.maxItems = 10,
  });

  @override
  State<DeliveryTimelineWidget> createState() => _DeliveryTimelineWidgetState();
}

class _DeliveryTimelineWidgetState extends State<DeliveryTimelineWidget> {
  final DeliveryTimelineService _timelineService = DeliveryTimelineService();
  final TextEditingController _searchController = TextEditingController();
  List<DeliveryTimelineItem> _timelineItems = [];
  List<DeliveryTimelineItem> _filteredTimelineItems = [];
  DeliveryStats? _stats;
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadRealCustomerData();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.toLowerCase();
      _filterTimelineItems();
    });
  }

  void _filterTimelineItems() {
    if (_searchQuery.isEmpty) {
      _filteredTimelineItems = List.from(_timelineItems);
    } else {
      _filteredTimelineItems = _timelineItems.where((item) {
        return item.customerId.toLowerCase().contains(_searchQuery) ||
               item.customerName.toLowerCase().contains(_searchQuery) ||
               item.routeCode.toLowerCase().contains(_searchQuery);
      }).toList();
    }
  }

  Future<void> _loadRealCustomerData() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      print('🔄 Loading real customer data...');
      
      // ดึงข้อมูลจริงจากรหัสลูกค้าเท่านั้น ไม่ต้องใช้รหัสพนักงาน
      final timelineItems = await _timelineService.getCustomerDeliveryTimeline(
        limit: widget.maxItems,
      );
      
      final stats = await _timelineService.getCustomerDeliveryStats();
      
      if (!mounted) return;
      
      print('📊 Customer timeline loaded: ${timelineItems.length} items');

      setState(() {
        _timelineItems = timelineItems;
        _filteredTimelineItems = List.from(timelineItems);
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      print('❌ Error loading customer timeline data: $e');
      if (!mounted) return;
      
      setState(() {
        _isLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถโหลดข้อมูลลูกค้าได้: $e'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'ลองใหม่',
              textColor: Colors.white,
              onPressed: _loadRealCustomerData,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 16),
          _buildSearchField(),
          const SizedBox(height: 16),
          if (_stats != null) _buildStatsRow(),
          const SizedBox(height: 16),
          _buildTimelineContent(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.people,
            color: Colors.blue,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Timeline ลูกค้า',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'ข้อมูลการรับและจัดส่งของลูกค้า',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        if (_isLoading)
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        else
          IconButton(
            onPressed: _loadRealCustomerData,
            icon: const Icon(
              Icons.refresh,
              color: Colors.white,
            ),
          ),
      ],
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.2),
        ),
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: 'ค้นหารหัสลูกค้า หรือชื่อลูกค้า...',
          hintStyle: TextStyle(
            color: Colors.white.withOpacity(0.5),
          ),
          prefixIcon: Icon(
            Icons.search,
            color: Colors.white.withOpacity(0.7),
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                  },
                  icon: Icon(
                    Icons.clear,
                    color: Colors.white.withOpacity(0.7),
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.2),
        ),
      ),
      child: Row(
        children: [
          _buildStatItem(
            icon: Icons.person,
            label: 'ลูกค้าทั้งหมด',
            value: '${_stats!.totalCustomers}',
            color: Colors.blue,
          ),
          const SizedBox(width: 16),
          _buildStatItem(
            icon: Icons.local_shipping,
            label: 'รับวันนี้',
            value: '${_stats!.todayPickups}',
            color: Colors.orange,
          ),
          const SizedBox(width: 16),
          _buildStatItem(
            icon: Icons.check_circle,
            label: 'ส่งวันนี้',
            value: '${_stats!.todayDeliveries}',
            color: Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 11,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineContent() {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    if (_filteredTimelineItems.isEmpty) {
      return _buildEmptyState();
    }

    return Column(
      children: [
        const Divider(color: Colors.white24),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'พบ ${_filteredTimelineItems.length} รายการ',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 12,
              ),
            ),
            if (_searchQuery.isNotEmpty)
              Text(
                'กรองจาก ${_timelineItems.length} รายการ',
                style: TextStyle(
                  color: Colors.blue.withOpacity(0.7),
                  fontSize: 12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _filteredTimelineItems.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            return _buildTimelineItem(_filteredTimelineItems[index]);
          },
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final isFiltered = _searchQuery.isNotEmpty;
    
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(
            isFiltered ? Icons.search_off : Icons.people_outline,
            color: Colors.white.withOpacity(0.5),
            size: 48,
          ),
          const SizedBox(height: 16),
          Text(
            isFiltered ? 'ไม่พบข้อมูลที่ค้นหา' : 'ยังไม่มีข้อมูลลูกค้า',
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isFiltered 
                ? 'ลองเปลี่ยนคำค้นหาหรือล้างตัวกรอง'
                : 'เมื่อมีการรับหรือจัดส่งให้ลูกค้าจะแสดงที่นี่',
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (isFiltered)
            ElevatedButton.icon(
              onPressed: () {
                _searchController.clear();
              },
              icon: const Icon(Icons.clear),
              label: const Text('ล้างการค้นหา'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.withOpacity(0.8),
                foregroundColor: Colors.white,
              ),
            )
          else
            ElevatedButton.icon(
              onPressed: () {
                print('🔄 Manual refresh triggered');
                _loadRealCustomerData();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('ลองอีกครั้ง'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.withOpacity(0.8),
                foregroundColor: Colors.white,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(DeliveryTimelineItem item) {
    final iconData = _getStatusIcon(item.status);
    final iconColor = _getStatusColor(item.status);
    
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: iconColor.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          // Status Icon
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              iconData,
              color: iconColor,
              size: 16,
            ),
          ),
          
          const SizedBox(width: 12),
          
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Customer ID Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.purple.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.customerId,
                        style: const TextStyle(
                          color: Colors.purple,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.customerName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        item.routeCode,
                        style: const TextStyle(
                          color: Colors.blue,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                
                const SizedBox(height: 6),
                
                Text(
                  item.statusText,
                  style: TextStyle(
                    color: iconColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                
                if (item.note != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.note!,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                
                const SizedBox(height: 4),
                
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      color: Colors.white.withOpacity(0.5),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      item.timeAgo,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 11,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${item.shipmentNumbers.length} รายการ',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getStatusIcon(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.pending:
        return Icons.schedule;
      case DeliveryStatus.picked:
        return Icons.local_shipping;
      case DeliveryStatus.shipping:
        return Icons.local_shipping_outlined;
      case DeliveryStatus.delivered:
        return Icons.check_circle;
      case DeliveryStatus.failed:
        return Icons.error;
    }
  }

  Color _getStatusColor(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.pending:
        return Colors.grey;
      case DeliveryStatus.picked:
        return Colors.orange;
      case DeliveryStatus.shipping:
        return Colors.blue;
      case DeliveryStatus.delivered:
        return Colors.green;
      case DeliveryStatus.failed:
        return Colors.red;
    }
  }
}