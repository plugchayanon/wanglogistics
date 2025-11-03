class Vehicle {
  final String id;
  final String licenseNumber;
  final String? vehicleType;
  final String? registrationImageUrl;
  final String? compulsoryInsuranceImageUrl;
  final String? carInsuranceImageUrl;
  final DateTime createdAt;
  final String createdBy;
  final bool isActive;

  // เพิ่ม getter สำหรับ licensePlate ที่ใช้ใน widget
  String get licensePlate => licenseNumber;

  Vehicle({
    required this.id,
    required this.licenseNumber,
    this.vehicleType,
    this.registrationImageUrl,
    this.compulsoryInsuranceImageUrl,
    this.carInsuranceImageUrl,
    required this.createdAt,
    required this.createdBy,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'licenseNumber': licenseNumber,
      'vehicleType': vehicleType,
      'registrationImageUrl': registrationImageUrl,
      'compulsoryInsuranceImageUrl': compulsoryInsuranceImageUrl,
      'carInsuranceImageUrl': carInsuranceImageUrl,
      'createdAt': createdAt,
      'createdBy': createdBy,
      'isActive': isActive,
    };
  }

  factory Vehicle.fromMap(Map<String, dynamic> map, String id) {
    return Vehicle(
      id: id,
      licenseNumber: map['licenseNumber'] ?? '',
      vehicleType: map['vehicleType'],
      registrationImageUrl: map['registrationImageUrl'],
      compulsoryInsuranceImageUrl: map['compulsoryInsuranceImageUrl'],
      carInsuranceImageUrl: map['carInsuranceImageUrl'],
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      createdBy: map['createdBy'] ?? '',
      isActive: map['isActive'] ?? true,
    );
  }
}
