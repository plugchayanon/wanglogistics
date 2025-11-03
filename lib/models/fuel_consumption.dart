class FuelConsumption {
  final String id;
  final String vehicleLicense;
  final String userId;
  final double mileageReading;
  final String mileageImageUrl;
  final double fuelAmount;
  final double fuelPrice; // ราคาน้ำมันต่อลิตร
  final double totalCost; // ค่าน้ำมันรวม
  final String pumpNumberImageUrl; // รูปเลขที่ปั้ม
  final String? receiptImageUrl; // รูปบิล/ใบเสร็จ (ตัวเลือก)
  final String carImageUrl; // รูปรถ
  final DateTime recordedAt;
  final String? notes;
  final double? latitude; // พิกัด GPS - ละติจูด
  final double? longitude; // พิกัด GPS - ลองติจูด
  final String? locationAddress; // ที่อยู่ที่บันทึกได้

  FuelConsumption({
    required this.id,
    required this.vehicleLicense,
    required this.userId,
    required this.mileageReading,
    required this.mileageImageUrl,
    required this.fuelAmount,
    required this.fuelPrice,
    required this.totalCost,
    required this.pumpNumberImageUrl,
    this.receiptImageUrl,
    required this.carImageUrl,
    required this.recordedAt,
    this.notes,
    this.latitude,
    this.longitude,
    this.locationAddress,
  });

  factory FuelConsumption.fromMap(Map<String, dynamic> map) {
    return FuelConsumption(
      id: map['id'] ?? '',
      vehicleLicense: map['vehicleLicense'] ?? '',
      userId: map['userId'] ?? '',
      mileageReading: (map['mileageReading'] ?? 0.0).toDouble(),
      mileageImageUrl: map['mileageImageUrl'] ?? '',
      fuelAmount: (map['fuelAmount'] ?? 0.0).toDouble(),
      fuelPrice: (map['fuelPrice'] ?? 0.0).toDouble(),
      totalCost: (map['totalCost'] ?? 0.0).toDouble(),
      pumpNumberImageUrl: map['pumpNumberImageUrl'] ?? '',
      receiptImageUrl: map['receiptImageUrl'], // อนุญาตให้เป็น null
      carImageUrl: map['carImageUrl'] ?? '',
      recordedAt: DateTime.parse(map['recordedAt'] ?? DateTime.now().toIso8601String()),
      notes: map['notes'],
      latitude: map['latitude']?.toDouble(),
      longitude: map['longitude']?.toDouble(),
      locationAddress: map['locationAddress'],
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> data = {
      'id': id,
      'vehicleLicense': vehicleLicense,
      'userId': userId,
      'mileageReading': mileageReading,
      'mileageImageUrl': mileageImageUrl,
      'fuelAmount': fuelAmount,
      'fuelPrice': fuelPrice,
      'totalCost': totalCost,
      'pumpNumberImageUrl': pumpNumberImageUrl,
      'carImageUrl': carImageUrl,
      'recordedAt': recordedAt.toIso8601String(),
    };
    
    // เพิ่มฟิลด์ที่เป็น optional เฉพาะที่มีค่า
    if (receiptImageUrl != null) {
      data['receiptImageUrl'] = receiptImageUrl;
    }
    if (notes != null) {
      data['notes'] = notes;
    }
    if (latitude != null) {
      data['latitude'] = latitude;
    }
    if (longitude != null) {
      data['longitude'] = longitude;
    }
    if (locationAddress != null) {
      data['locationAddress'] = locationAddress;
    }
    
    return data;
  }

  FuelConsumption copyWith({
    String? id,
    String? vehicleLicense,
    String? userId,
    double? mileageReading,
    String? mileageImageUrl,
    double? fuelAmount,
    double? fuelPrice,
    double? totalCost,
    String? pumpNumberImageUrl,
    String? receiptImageUrl,
    String? carImageUrl,
    DateTime? recordedAt,
    String? notes,
    double? latitude,
    double? longitude,
    String? locationAddress,
  }) {
    return FuelConsumption(
      id: id ?? this.id,
      vehicleLicense: vehicleLicense ?? this.vehicleLicense,
      userId: userId ?? this.userId,
      mileageReading: mileageReading ?? this.mileageReading,
      mileageImageUrl: mileageImageUrl ?? this.mileageImageUrl,
      fuelAmount: fuelAmount ?? this.fuelAmount,
      fuelPrice: fuelPrice ?? this.fuelPrice,
      totalCost: totalCost ?? this.totalCost,
      pumpNumberImageUrl: pumpNumberImageUrl ?? this.pumpNumberImageUrl,
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      carImageUrl: carImageUrl ?? this.carImageUrl,
      recordedAt: recordedAt ?? this.recordedAt,
      notes: notes ?? this.notes,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationAddress: locationAddress ?? this.locationAddress,
    );
  }

  @override
  String toString() {
    return 'FuelConsumption{id: $id, vehicleLicense: $vehicleLicense, mileageReading: $mileageReading, fuelAmount: $fuelAmount, recordedAt: $recordedAt}';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    
    return other is FuelConsumption &&
      other.id == id &&
      other.vehicleLicense == vehicleLicense &&
      other.userId == userId &&
      other.mileageReading == mileageReading &&
      other.mileageImageUrl == mileageImageUrl &&
      other.fuelAmount == fuelAmount &&
      other.fuelPrice == fuelPrice &&
      other.totalCost == totalCost &&
      other.pumpNumberImageUrl == pumpNumberImageUrl &&
      other.receiptImageUrl == receiptImageUrl &&
      other.carImageUrl == carImageUrl &&
      other.recordedAt == recordedAt &&
      other.notes == notes &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.locationAddress == locationAddress;
  }

  @override
  int get hashCode {
    return id.hashCode ^
      vehicleLicense.hashCode ^
      userId.hashCode ^
      mileageReading.hashCode ^
      mileageImageUrl.hashCode ^
      fuelAmount.hashCode ^
      fuelPrice.hashCode ^
      totalCost.hashCode ^
      pumpNumberImageUrl.hashCode ^
      receiptImageUrl.hashCode ^
      carImageUrl.hashCode ^
      recordedAt.hashCode ^
      notes.hashCode ^
      latitude.hashCode ^
      longitude.hashCode ^
      locationAddress.hashCode;
  }
}