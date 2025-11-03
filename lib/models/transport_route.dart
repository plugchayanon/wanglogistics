class TransportRoute {
  final String id;
  final String routeName;
  final String startLocation;
  final String endLocation;
  final double distance; // in kilometers
  final double estimatedDuration; // in hours
  final String description;
  final bool isActive;

  TransportRoute({
    required this.id,
    required this.routeName,
    required this.startLocation,
    required this.endLocation,
    required this.distance,
    required this.estimatedDuration,
    required this.description,
    this.isActive = true,
  });

  factory TransportRoute.fromMap(Map<String, dynamic> map) {
    return TransportRoute(
      id: map['id'] ?? '',
      routeName: map['routeName'] ?? '',
      startLocation: map['startLocation'] ?? '',
      endLocation: map['endLocation'] ?? '',
      distance: (map['distance'] ?? 0.0).toDouble(),
      estimatedDuration: (map['estimatedDuration'] ?? 0.0).toDouble(),
      description: map['description'] ?? '',
      isActive: map['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'routeName': routeName,
      'startLocation': startLocation,
      'endLocation': endLocation,
      'distance': distance,
      'estimatedDuration': estimatedDuration,
      'description': description,
      'isActive': isActive,
    };
  }

  @override
  String toString() {
    return '$routeName ($startLocation → $endLocation)';
  }

  String get displayName => routeName;
  String get fullDescription => '$routeName: $startLocation → $endLocation ($distance'+'km, $estimatedDuration'+'ชม.)';
}
