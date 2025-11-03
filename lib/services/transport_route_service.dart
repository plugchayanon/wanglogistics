import '../models/transport_route.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TransportRouteService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // ข้อมูลเริ่มต้นสำหรับ routes (จะถูกแทนที่ด้วยข้อมูลจาก Firebase)
  static final List<TransportRoute> _defaultRoutes = [
    TransportRoute(
      id: 'route001',
      routeName: 'เส้นทางกรุงเทพ-ชลบุรี',
      startLocation: 'กรุงเทพมหานคร',
      endLocation: 'ชลบุรี',
      distance: 80.5,
      estimatedDuration: 1.5,
      description: 'เส้นทางหลักสำหรับการขนส่งสินค้าไปชลบุรี',
    ),
    TransportRoute(
      id: 'route002',
      routeName: 'เส้นทางกรุงเทพ-ระยอง',
      startLocation: 'กรุงเทพมหานคร',
      endLocation: 'ระยอง',
      distance: 200.3,
      estimatedDuration: 3.0,
      description: 'เส้นทางไปท่าเรือแหลมฉบัง',
    ),
    TransportRoute(
      id: 'route003',
      routeName: 'เส้นทางกรุงเทพ-นครปฐม',
      startLocation: 'กรุงเทพมหานคร',
      endLocation: 'นครปฐม',
      distance: 56.2,
      estimatedDuration: 1.0,
      description: 'เส้นทางในจังหวัดใกล้เคียง',
    ),
    TransportRoute(
      id: 'route004',
      routeName: 'เส้นทางกรุงเทพ-สมุทรปราการ',
      startLocation: 'กรุงเทพมหานคร',
      endLocation: 'สมุทรปราการ',
      distance: 30.7,
      estimatedDuration: 0.8,
      description: 'เส้นทางใกล้ ๆ ในพื้นที่ปริมณฑล',
    ),
    TransportRoute(
      id: 'route005',
      routeName: 'เส้นทางกรุงเทพ-อยุธยา',
      startLocation: 'กรุงเทพมหานคร',
      endLocation: 'พระนครศรีอยุธยา',
      distance: 85.4,
      estimatedDuration: 1.7,
      description: 'เส้นทางไปจังหวัดอยุธยา',
    ),
  ];

  /// ดึงรายการ routes ทั้งหมด
  Future<List<TransportRoute>> getAllRoutes() async {
    // ในอนาคตจะต่อกับ API จริง
    try {
      // พยายามดึงข้อมูลจาก Firebase ก่อน
      final snapshot = await _firestore.collection('routes').get();
      if (snapshot.docs.isNotEmpty) {
        final routes = snapshot.docs.map((doc) {
          final data = doc.data();
          return TransportRoute(
            id: doc.id,
            routeName: data['routeName'] ?? '',
            startLocation: data['startLocation'] ?? '',
            endLocation: data['endLocation'] ?? '',
            distance: (data['distance'] ?? 0.0).toDouble(),
            estimatedDuration: (data['estimatedDuration'] ?? 0.0).toDouble(),
            description: data['description'] ?? '',
          );
        }).toList();
        return routes.where((route) => route.isActive).toList();
      }
    } catch (e) {
      print('TransportRouteService: Error loading from Firebase: $e');
    }
    
    // หากไม่สามารถดึงจาก Firebase ได้ ใช้ข้อมูลเริ่มต้น
    return List.from(_defaultRoutes.where((route) => route.isActive));
  }

  /// ดึงรายการชื่อ routes สำหรับ dropdown
  Future<List<String>> getRouteNames() async {
    final routes = await getAllRoutes();
    final routeNames = routes.map((route) => route.routeName).toList();
    // print('TransportRouteService: Found ${routeNames.length} route names');
    return routeNames;
  }

  /// ค้นหา route ตาม ID
  Future<TransportRoute?> getRouteById(String id) async {
    final routes = await getAllRoutes();
    try {
      return routes.firstWhere((route) => route.id == id);
    } catch (e) {
      return null;
    }
  }

  /// ค้นหา route ตามชื่อ
  Future<TransportRoute?> getRouteByName(String routeName) async {
    final routes = await getAllRoutes();
    try {
      return routes.firstWhere((route) => route.routeName == routeName);
    } catch (e) {
      return null;
    }
  }

  /// ดึงข้อมูล route ที่แนะนำตามระยะทาง
  Future<List<TransportRoute>> getRecommendedRoutes({int limit = 3}) async {
    final routes = await getAllRoutes();
    // เรียงตามระยะทางจากน้อยไปมาก
    routes.sort((a, b) => a.distance.compareTo(b.distance));
    return routes.take(limit).toList();
  }
}
