import 'package:flutter/material.dart';
import '../../models/customer_delivery_group.dart';
import '../../models/shipping_item.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../screens/shipping_detail_screen.dart';
import '../../models/member.dart';

class SmartGroupingShippingWidget extends StatefulWidget {
  final List<ShippingItem> shippingItems;
  final Member member;
  final VoidCallback? onRefresh;

  const SmartGroupingShippingWidget({
    super.key,
    required this.shippingItems,
    required this.member,
    this.onRefresh,
  });

  @override
  State<SmartGroupingShippingWidget> createState() => _SmartGroupingShippingWidgetState();
}

class _SmartGroupingShippingWidgetState extends State<SmartGroupingShippingWidget> {
  List<CustomerDeliveryGroup> _customerGroups = [];
  String _selectedFilter = 'all'; // 'all', 'pending', 'shipped', 'delivered'

  @override
  void initState() {
    super.initState();
    _updateCustomerGroups();
  }

  @override
  void didUpdateWidget(SmartGroupingShippingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shippingItems != widget.shippingItems) {
      _updateCustomerGroups();
    }
  }

  void _updateCustomerGroups() {
    setState(() {
      _customerGroups = CustomerDeliveryGroup.groupFromShippingItems(widget.shippingItems);
    });
  }

  List<CustomerDeliveryGroup> get _filteredGroups {
    if (_selectedFilter == 'all') return _customerGroups;
    
    return _customerGroups.where((group) {
      switch (_selectedFilter) {
        case 'pending':
          return group.overallStatus == 'pending';
        case 'shipped':
          return group.overallStatus == 'shipped';
        case 'delivered':
          return group.overallStatus == 'delivered';
        default:
          return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (_customerGroups.isEmpty) {
      return _buildEmptyState();
    }

    return Column(
      children: [
        Expanded(
          child: _buildGroupList(),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return GlassContainer(
      child: const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(Icons.local_shipping_outlined, color: Colors.white54, size: 48),
              SizedBox(height: 12),
              Text(
                'ไม่มีรายการจัดส่ง',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              SizedBox(height: 4),
              Text(
                'รายการจัดส่งจะแสดงที่นี่เมื่อมีการรับพัสดุ',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupList() {
    final filteredGroups = _filteredGroups;
    
    return Expanded(
      child: ListView.builder(
        itemCount: filteredGroups.length,
        itemBuilder: (context, index) {
          final group = filteredGroups[index];
          return _buildCustomerGroupCard(group);
        },
      ),
    );
  }

  Widget _buildCustomerGroupCard(CustomerDeliveryGroup group) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        child: ExpansionTile(
          title: _buildGroupHeader(group),
          subtitle: _buildGroupSubtitle(group),
          leading: _buildGroupIcon(group),
          trailing: _buildGroupStatus(group),
          children: [
            if (group.hasGoods) _buildItemCard(group.goods!, 'ลังสินค้า', Icons.inventory_2),
            if (group.hasInvoices) _buildItemCard(group.invoices!, 'ใบวางบิล', Icons.receipt_long),
            _buildGroupActions(group),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupHeader(CustomerDeliveryGroup group) {
    return Text(
      '${group.customerName} (${group.routeCode})',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildGroupSubtitle(CustomerDeliveryGroup group) {
    return Text(
      '${group.totalItems} รายการ • ${group.statusDescription}',
      style: const TextStyle(color: Colors.white70, fontSize: 12),
    );
  }

  Widget _buildGroupIcon(CustomerDeliveryGroup group) {
    if (group.customerImage != null && group.customerImage!.isNotEmpty) {
      return CircleAvatar(
        radius: 20,
        backgroundImage: NetworkImage(group.customerImage!),
        onBackgroundImageError: (_, __) {},
        child: group.customerImage!.isEmpty 
            ? const Icon(Icons.store, color: Colors.white54)
            : null,
      );
    }
    
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.store, color: Colors.blue, size: 20),
    );
  }

  Widget _buildGroupStatus(CustomerDeliveryGroup group) {
    Color statusColor;
    IconData statusIcon;
    
    switch (group.overallStatus) {
      case 'delivered':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'shipped':
        statusColor = Colors.orange;
        statusIcon = Icons.local_shipping;
        break;
      default:
        statusColor = Colors.blue;
        statusIcon = Icons.pending_actions;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: Icon(statusIcon, color: statusColor, size: 16),
    );
  }

  Widget _buildItemCard(ShippingItem item, String typeName, IconData icon) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  typeName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${item.shipmentNumbers.length} รายการ • ${item.status}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => _navigateToDelivery(item),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.withOpacity(0.8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: const Text('จัดส่ง', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupActions(CustomerDeliveryGroup group) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          if (group.canDeliverTogether) ...[
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _deliverAll(group),
                icon: const Icon(Icons.local_shipping, size: 16),
                label: const Text('จัดส่งทั้งหมด'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.withOpacity(0.8),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _showGroupDetail(group),
              icon: const Icon(Icons.info_outline, size: 16),
              label: const Text('ดูรายละเอียด'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: BorderSide(color: Colors.white.withOpacity(0.3)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToDelivery(ShippingItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShippingDetailScreen(
          shippingItem: item,
          member: widget.member,
        ),
      ),
    ).then((_) {
      // รีเฟรชข้อมูลหลังกลับมา
      if (widget.onRefresh != null) {
        widget.onRefresh!();
      }
    });
  }

  void _deliverAll(CustomerDeliveryGroup group) async {
    // TODO: Implement batch delivery
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('จัดส่งทั้งหมด'),
        content: Text('จัดส่งทั้งลังสินค้าและใบวางบิลให้ ${group.customerName}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('ยกเลิก'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigate to combined delivery screen
              if (group.goods != null) {
                _navigateToDelivery(group.goods!);
              }
            },
            child: const Text('ยืนยัน'),
          ),
        ],
      ),
    );
  }

  void _showGroupDetail(CustomerDeliveryGroup group) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.purple.withOpacity(0.9),
              Colors.blue.withOpacity(0.9),
            ],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              group.customerName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('รหัสลูกค้า', group.customerCode),
            _buildDetailRow('เส้นทาง', '${group.routeCode} - ${group.routeName}'),
            _buildDetailRow('รายการทั้งหมด', '${group.totalItems} รายการ'),
            _buildDetailRow('สแกนแล้ว', '${group.scannedItems} รายการ'),
            _buildDetailRow('ความคืบหน้า', '${group.progressPercentage.toStringAsFixed(1)}%'),
            _buildDetailRow('สถานะ', group.statusDescription),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}