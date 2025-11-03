class ShippingItem {
  final String id;
  final String memCode;
  final String memName;
  final String memAddress;
  final String memImg;
  final String routeCode;
  final String routeName;
  final String vehicleId;
  final String userId;
  final List<String> shipmentNumbers;
  final DateTime shippedAt;
  final DateTime updatedAt;                    // ✅ เพิ่ม updatedAt
  final double? latitude;
  final double? longitude;
  final String status;
  final String? deliveryNote;
  final List<String> deliveryPhotos;
  final String? dataType;                      // ✅ เพิ่ม dataType
  final Map<String, bool> scannedShipments;    // ✅ เพิ่ม scannedShipments
  final String? originalDateKey;               // ✅ เพิ่ม originalDateKey

  ShippingItem({
    required this.id,
    required this.memCode,
    required this.memName,
    required this.memAddress,
    required this.memImg,
    required this.routeCode,
    required this.routeName,
    required this.vehicleId,
    required this.userId,
    required this.shipmentNumbers,
    required this.shippedAt,
    required this.updatedAt,                   // ✅ เพิ่ม updatedAt
    this.latitude,
    this.longitude,
    required this.status,
    this.deliveryNote,
    this.deliveryPhotos = const [],
    this.dataType,                             // ✅ เพิ่ม dataType
    this.scannedShipments = const {},          // ✅ เพิ่ม scannedShipments
    this.originalDateKey,                      // ✅ เพิ่ม originalDateKey
  });

  factory ShippingItem.fromFirestore(Map<String, dynamic> data) {
    // จัดการ shipmentNumbers
    List<String> shipmentNumbers = [];
    if (data['shipmentNumbers'] != null) {
      shipmentNumbers = List<String>.from(data['shipmentNumbers']);
    } else if (data['scannedShipments'] is List) {
      shipmentNumbers = List<String>.from(data['scannedShipments']);
    }
    
    // จัดการ scannedShipments map
    Map<String, bool> scannedShipments = {};
    if (data['scannedShipments'] is Map) {
      scannedShipments = Map<String, bool>.from(data['scannedShipments']);
    }

    return ShippingItem(
      id: data['id'] ?? '',
      memCode: data['memCode'] ?? '',
      memName: data['memName'] ?? '',
      memAddress: data['memAddress'] ?? '',
      memImg: data['memImg'] ?? '',
      routeCode: data['routeCode'] ?? '',
      routeName: data['routeName'] ?? '',
      vehicleId: data['vehicleId'] ?? '',
      userId: data['userId'] ?? '',
      shipmentNumbers: shipmentNumbers,
      shippedAt: data['scannedAt']?.toDate() ?? DateTime.now(),
      updatedAt: data['updatedAt']?.toDate() ?? DateTime.now(),
      latitude: data['latitude']?.toDouble(),
      longitude: data['longitude']?.toDouble(),
      status: data['status'] ?? 'shipped',
      deliveryNote: data['deliveryNote'],
      deliveryPhotos: List<String>.from(data['deliveryPhotos'] ?? []),
      dataType: data['dataType'],
      scannedShipments: scannedShipments,
      originalDateKey: data['originalDateKey'], // ✅ ดึง originalDateKey จาก Firebase
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'memCode': memCode,
      'memName': memName,
      'memAddress': memAddress,
      'memImg': memImg,
      'routeCode': routeCode,
      'routeName': routeName,
      'vehicleId': vehicleId,
      'userId': userId,
      'shipmentNumbers': shipmentNumbers,       // ✅ เก็บเป็น array
      'scannedShipments': scannedShipments,     // ✅ เก็บเป็น map
      'scannedAt': shippedAt,
      'updatedAt': updatedAt,                   // ✅ เพิ่ม updatedAt
      'latitude': latitude,
      'longitude': longitude,
      'status': status,
      'deliveryNote': deliveryNote,
      'deliveryPhotos': deliveryPhotos,
      'dataType': dataType,                     // ✅ เพิ่ม dataType
      'originalDateKey': originalDateKey,       // ✅ บันทึก originalDateKey
    };
  }

  ShippingItem copyWith({
    String? id,
    String? memCode,
    String? memName,
    String? memAddress,
    String? memImg,
    String? routeCode,
    String? routeName,
    String? vehicleId,
    String? userId,
    List<String>? shipmentNumbers,
    DateTime? shippedAt,
    DateTime? updatedAt,                      // ✅ เพิ่ม updatedAt
    double? latitude,
    double? longitude,
    String? status,
    String? deliveryNote,
    List<String>? deliveryPhotos,
    String? dataType,                         // ✅ เพิ่ม dataType
    Map<String, bool>? scannedShipments,      // ✅ เพิ่ม scannedShipments
    String? originalDateKey,                  // ✅ เพิ่ม originalDateKey
  }) {
    return ShippingItem(
      id: id ?? this.id,
      memCode: memCode ?? this.memCode,
      memName: memName ?? this.memName,
      memAddress: memAddress ?? this.memAddress,
      memImg: memImg ?? this.memImg,
      routeCode: routeCode ?? this.routeCode,
      routeName: routeName ?? this.routeName,
      vehicleId: vehicleId ?? this.vehicleId,
      userId: userId ?? this.userId,
      shipmentNumbers: shipmentNumbers ?? this.shipmentNumbers,
      shippedAt: shippedAt ?? this.shippedAt,
      updatedAt: updatedAt ?? this.updatedAt,           // ✅ เพิ่ม updatedAt
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      status: status ?? this.status,
      deliveryNote: deliveryNote ?? this.deliveryNote,
      deliveryPhotos: deliveryPhotos ?? this.deliveryPhotos,
      dataType: dataType ?? this.dataType,             // ✅ เพิ่ม dataType
      scannedShipments: scannedShipments ?? this.scannedShipments, // ✅ เพิ่ม scannedShipments
      originalDateKey: originalDateKey ?? this.originalDateKey, // ✅ เพิ่ม originalDateKey
    );
  }
}