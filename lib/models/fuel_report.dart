class FuelReport {
  final String vehicleId;
  final String date;
  final double mileageReading;
  final double fuelAmount;
  final double fuelPrice;
  final double totalCost;
  final String mileageImageUrl;
  final String fuelImageUrl; // backward compatibility
  final String? pumpNumberImageUrl;
  final String? receiptImageUrl;
  final String? carImageUrl;
  final String userId;
  final DateTime timestamp;
  final String? notes;
  final double? latitude;
  final double? longitude;
  final String? locationAddress;

  FuelReport({
    required this.vehicleId,
    required this.date,
    required this.mileageReading,
    required this.fuelAmount,
    required this.fuelPrice,
    required this.totalCost,
    required this.mileageImageUrl,
    required this.fuelImageUrl,
    this.pumpNumberImageUrl,
    this.receiptImageUrl,
    this.carImageUrl,
    required this.userId,
    required this.timestamp,
    this.notes,
    this.latitude,
    this.longitude,
    this.locationAddress,
  });

  factory FuelReport.fromFirestore(Map<String, dynamic> data) {
    return FuelReport(
      vehicleId: data['vehicleLicense'] ?? '', // ใช้ vehicleLicense จากข้อมูลจริง
      date: data['date'] ?? '',
      mileageReading: (data['mileageReading'] ?? 0).toDouble(),
      fuelAmount: (data['fuelAmount'] ?? 0).toDouble(),
      fuelPrice: (data['fuelPrice'] ?? 0).toDouble(),
      totalCost: (data['totalCost'] ?? 0).toDouble(),
      mileageImageUrl: data['mileageImageUrl'] ?? '',
      fuelImageUrl: data['fuelImageUrl'] ?? '', // backward compatibility
      pumpNumberImageUrl: data['pumpNumberImageUrl'],
      receiptImageUrl: data['receiptImageUrl'],
      carImageUrl: data['carImageUrl'],
      userId: data['userId'] ?? '',
      timestamp: data['recordedAt'] != null 
          ? DateTime.parse(data['recordedAt']) 
          : DateTime.now(), // ใช้ recordedAt จากข้อมูลจริง
      notes: data['notes'],
      latitude: data['latitude']?.toDouble(),
      longitude: data['longitude']?.toDouble(),
      locationAddress: data['locationAddress'],
    );
  }

  String get formattedDate {
    final day = timestamp.day.toString().padLeft(2, '0');
    final month = timestamp.month.toString().padLeft(2, '0');
    final year = (timestamp.year + 543).toString().substring(2); // แปลงเป็น พ.ศ. 2 หลัก
    return '$day/$month/$year';
  }

  String get timeString {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

class VehicleFuelSummary {
  final String vehicleId;
  final List<DayFuelSummary> dailySummaries;

  VehicleFuelSummary({
    required this.vehicleId,
    required this.dailySummaries,
  });
}

class DayFuelSummary {
  final String date;
  final double currentMileage;
  final double previousMileage;
  final double fuelAmount;
  final double fuelEfficiency;
  final List<FuelReport> records;

  DayFuelSummary({
    required this.date,
    required this.currentMileage,
    required this.previousMileage,
    required this.fuelAmount,
    required this.records,
  }) : fuelEfficiency = _calculateEfficiency(currentMileage, previousMileage, fuelAmount);

  static double _calculateEfficiency(double current, double previous, double fuel) {
    if (fuel <= 0) return 0.0;
    final distance = current - previous;
    if (distance <= 0) return 0.0;
    return distance / fuel;
  }

  String get formattedEfficiency {
    if (fuelEfficiency <= 0) return 'ไม่สามารถคำนวณได้';
    return '${fuelEfficiency.toStringAsFixed(2)} กม./ลิตร';
  }

  String get distanceString {
    final distance = currentMileage - previousMileage;
    if (distance <= 0) return 'ไม่มีข้อมูล';
    return '${distance.toStringAsFixed(1)} กม.';
  }
}
