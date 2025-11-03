import '../models/shipping_item.dart';

/// Model สำหรับจัดกลุ่มข้อมูลการจัดส่งของลูกค้า
/// รองรับการแยกข้อมูล goods และ invoices แต่แสดงผลรวมกัน
class CustomerDeliveryGroup {
  final String customerCode;
  final String customerName;
  final String? customerImage;
  final String routeCode;
  final String routeName;
  final ShippingItem? goods;      // ลังสินค้า
  final ShippingItem? invoices;   // ใบวางบิล
  final DateTime lastUpdated;

  CustomerDeliveryGroup({
    required this.customerCode,
    required this.customerName,
    this.customerImage,
    required this.routeCode,
    required this.routeName,
    this.goods,
    this.invoices,
    required this.lastUpdated,
  });

  /// จำนวนรายการทั้งหมด
  int get totalItems {
    return (goods?.shipmentNumbers.length ?? 0) + 
           (invoices?.shipmentNumbers.length ?? 0);
  }

  /// จำนวนรายการที่สแกนแล้ว
  int get scannedItems {
    int goodsScanned = 0;
    int invoicesScanned = 0;
    
    if (goods != null) {
      goodsScanned = goods!.scannedShipments.values.where((v) => v).length;
    }
    
    if (invoices != null) {
      invoicesScanned = invoices!.scannedShipments.values.where((v) => v).length;
    }
    
    return goodsScanned + invoicesScanned;
  }

  /// เปอร์เซ็นต์ความคืบหน้า
  double get progressPercentage {
    if (totalItems == 0) return 0.0;
    return (scannedItems / totalItems) * 100;
  }

  /// มีลังสินค้าหรือไม่
  bool get hasGoods => goods != null;

  /// มีใบวางบิลหรือไม่
  bool get hasInvoices => invoices != null;

  /// สามารถจัดส่งพร้อมกันได้หรือไม่
  bool get canDeliverTogether => hasGoods && hasInvoices;

  /// สถานะโดยรวม
  String get overallStatus {
    if (!hasGoods && !hasInvoices) return 'no_data';
    
    final goodsStatus = goods?.status ?? 'pending';
    final invoicesStatus = invoices?.status ?? 'pending';
    
    if (goodsStatus == 'delivered' && invoicesStatus == 'delivered') {
      return 'delivered';
    } else if (goodsStatus == 'shipped' || invoicesStatus == 'shipped') {
      return 'shipped';
    } else {
      return 'pending';
    }
  }

  /// คำอธิบายสถานะ
  String get statusDescription {
    switch (overallStatus) {
      case 'delivered':
        return 'จัดส่งสำเร็จทั้งหมด';
      case 'shipped':
        return 'รับพัสดุแล้ว';
      case 'pending':
        return 'รอการรับพัสดุ';
      default:
        return 'ไม่มีข้อมูล';
    }
  }

  /// สีสถานะ
  String get statusColorHex {
    switch (overallStatus) {
      case 'delivered':
        return '#4CAF50'; // เขียว
      case 'shipped':
        return '#FF9800'; // ส้ม
      case 'pending':
        return '#2196F3'; // น้ำเงิน
      default:
        return '#9E9E9E'; // เทา
    }
  }

  /// รายการ shipment ทั้งหมด
  List<String> get allShipmentNumbers {
    final List<String> allNumbers = [];
    
    if (goods != null) {
      allNumbers.addAll(goods!.shipmentNumbers);
    }
    
    if (invoices != null) {
      allNumbers.addAll(invoices!.shipmentNumbers);
    }
    
    return allNumbers;
  }

  /// รายการ shipment ที่สแกนแล้ว
  Map<String, bool> get allScannedShipments {
    final Map<String, bool> allScanned = {};
    
    if (goods != null) {
      allScanned.addAll(goods!.scannedShipments);
    }
    
    if (invoices != null) {
      allScanned.addAll(invoices!.scannedShipments);
    }
    
    return allScanned;
  }

  /// สร้างจากรายการ ShippingItem
  static List<CustomerDeliveryGroup> groupFromShippingItems(List<ShippingItem> items) {
    final Map<String, CustomerDeliveryGroup> groupMap = {};
    
    for (final item in items) {
      final key = '${item.memCode}_${item.routeCode}';
      
      if (groupMap.containsKey(key)) {
        // อัปเดตกลุ่มที่มีอยู่
        final existing = groupMap[key]!;
        
        if (item.dataType == 'goods') {
          groupMap[key] = CustomerDeliveryGroup(
            customerCode: existing.customerCode,
            customerName: existing.customerName,
            customerImage: existing.customerImage ?? item.memImg,
            routeCode: existing.routeCode,
            routeName: existing.routeName,
            goods: item,
            invoices: existing.invoices,
            lastUpdated: _getLatestDate(existing.lastUpdated, item.updatedAt),
          );
        } else if (item.dataType == 'invoices') {
          groupMap[key] = CustomerDeliveryGroup(
            customerCode: existing.customerCode,
            customerName: existing.customerName,
            customerImage: existing.customerImage ?? item.memImg,
            routeCode: existing.routeCode,
            routeName: existing.routeName,
            goods: existing.goods,
            invoices: item,
            lastUpdated: _getLatestDate(existing.lastUpdated, item.updatedAt),
          );
        }
      } else {
        // สร้างกลุ่มใหม่
        groupMap[key] = CustomerDeliveryGroup(
          customerCode: item.memCode,
          customerName: item.memName,
          customerImage: item.memImg,
          routeCode: item.routeCode,
          routeName: item.routeName,
          goods: item.dataType == 'goods' ? item : null,
          invoices: item.dataType == 'invoices' ? item : null,
          lastUpdated: item.updatedAt,
        );
      }
    }
    
    // เรียงตามเวลาอัปเดตล่าสุด
    final groups = groupMap.values.toList();
    groups.sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    
    return groups;
  }

  /// เปรียบเทียบวันที่และส่งคืนวันที่ล่าสุด
  static DateTime _getLatestDate(DateTime date1, DateTime date2) {
    return date1.isAfter(date2) ? date1 : date2;
  }

  @override
  String toString() {
    return 'CustomerDeliveryGroup(customerCode: $customerCode, '
           'customerName: $customerName, totalItems: $totalItems, '
           'scannedItems: $scannedItems, status: $overallStatus)';
  }
}