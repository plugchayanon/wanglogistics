enum DeliveryStatus {
  pending,    // รอการรับ
  picked,     // รับแล้ว
  shipping,   // กำลังจัดส่ง
  delivered,  // จัดส่งแล้ว
  failed,     // จัดส่งไม่สำเร็จ
}

class DeliveryTimelineItem {
  final String id;
  final String customerId;
  final String customerName;
  final String routeCode;
  final DeliveryStatus status;
  final DateTime timestamp;
  final List<String> shipmentNumbers;
  final String? note;
  final String? imageUrl;

  const DeliveryTimelineItem({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.routeCode,
    required this.status,
    required this.timestamp,
    required this.shipmentNumbers,
    this.note,
    this.imageUrl,
  });

  factory DeliveryTimelineItem.fromMap(Map<String, dynamic> map) {
    return DeliveryTimelineItem(
      id: map['id'] ?? '',
      customerId: map['customerId'] ?? '',
      customerName: map['customerName'] ?? '',
      routeCode: map['routeCode'] ?? '',
      status: DeliveryStatus.values.firstWhere(
        (e) => e.toString() == 'DeliveryStatus.${map['status']}',
        orElse: () => DeliveryStatus.pending,
      ),
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      shipmentNumbers: List<String>.from(map['shipmentNumbers'] ?? []),
      note: map['note'],
      imageUrl: map['imageUrl'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customerId': customerId,
      'customerName': customerName,
      'routeCode': routeCode,
      'status': status.toString().split('.').last,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'shipmentNumbers': shipmentNumbers,
      'note': note,
      'imageUrl': imageUrl,
    };
  }

  String get statusText {
    switch (status) {
      case DeliveryStatus.pending:
        return 'รอการรับ';
      case DeliveryStatus.picked:
        return 'รับพัสดุแล้ว';
      case DeliveryStatus.shipping:
        return 'กำลังจัดส่ง';
      case DeliveryStatus.delivered:
        return 'จัดส่งสำเร็จ';
      case DeliveryStatus.failed:
        return 'จัดส่งไม่สำเร็จ';
    }
  }

  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 0) {
      return '${difference.inDays} วันที่แล้ว';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else {
      return 'เมื่อสักครู่';
    }
  }
}

class DeliveryStats {
  final int todayPickups;
  final int todayDeliveries;
  final int totalPickups;
  final int totalDeliveries;
  final int totalCustomers;

  const DeliveryStats({
    required this.todayPickups,
    required this.todayDeliveries,
    required this.totalPickups,
    required this.totalDeliveries,
    required this.totalCustomers,
  });

  factory DeliveryStats.fromMap(Map<String, dynamic> map) {
    return DeliveryStats(
      todayPickups: map['todayPickups'] ?? 0,
      todayDeliveries: map['todayDeliveries'] ?? 0,
      totalPickups: map['totalPickups'] ?? 0,
      totalDeliveries: map['totalDeliveries'] ?? 0,
      totalCustomers: map['totalCustomers'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'todayPickups': todayPickups,
      'todayDeliveries': todayDeliveries,
      'totalPickups': totalPickups,
      'totalDeliveries': totalDeliveries,
      'totalCustomers': totalCustomers,
    };
  }

  double get deliveryRate {
    if (totalPickups == 0) return 0.0;
    return (totalDeliveries / totalPickups) * 100;
  }
}