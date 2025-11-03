import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/route.dart';

class RouteService {
  static const String _apiUrl = 'https://www.wangpharma.com/API/1061/route.php';
  static const String _collectionName = 'Logistics';
  static const String _documentId = 'routes';
  static const String _fieldName = 'routes';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// ดึงข้อมูลเส้นทางจาก API และบันทึกลง Firestore
  Future<List<Route>> syncRoutesFromAPI() async {
    try {
      print('RouteService: Starting sync from API...');
      
      // 1. ดึงข้อมูลจาก API
      final response = await http.get(
        Uri.parse(_apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception('Failed to fetch routes from API. Status: ${response.statusCode}');
      }

      // 2. แปลง JSON เป็น Route objects
      final List<dynamic> jsonData = json.decode(response.body);
      final List<Route> routes = jsonData
          .map((json) => Route.fromJson(json as Map<String, dynamic>))
          .toList();

      print('RouteService: Fetched ${routes.length} routes from API');

      // 3. บันทึกข้อมูลลง Firestore
      await _saveRoutesToFirestore(routes);

      print('RouteService: Successfully synced ${routes.length} routes');
      return routes;

    } catch (e) {
      print('RouteService: Error syncing routes from API: $e');
      rethrow;
    }
  }

  /// บันทึกข้อมูลเส้นทางลง Firestore
  Future<void> _saveRoutesToFirestore(List<Route> routes) async {
    try {
      // แปลง Route objects เป็น Maps
      final List<Map<String, dynamic>> routeData = routes
          .map((route) => route.toFirestore())
          .toList();

      // บันทึกลง Firestore ใน field routes
      await _firestore
          .collection(_collectionName)
          .doc(_documentId)
          .set({
            _fieldName: routeData,
            'last_sync': Timestamp.now(),
            'total_routes': routes.length,
          }, SetOptions(merge: true));

      print('RouteService: Saved ${routes.length} routes to Firestore');
    } catch (e) {
      print('RouteService: Error saving routes to Firestore: $e');
      rethrow;
    }
  }

  /// ดึงข้อมูลเส้นทางจาก Firestore (ไม่เรียก API)
  Future<List<Route>> getRoutesFromFirestore() async {
    try {
      print('RouteService: Loading routes from Firestore...');
      
      final doc = await _firestore
          .collection(_collectionName)
          .doc(_documentId)
          .get();

      if (!doc.exists) {
        print('RouteService: No routes found in Firestore');
        return [];
      }

      final data = doc.data();
      if (data == null || !data.containsKey(_fieldName)) {
        print('RouteService: No routes field found in Firestore');
        return [];
      }

      final List<dynamic> routesData = data[_fieldName] as List<dynamic>;
      final List<Route> routes = routesData
          .map((routeMap) => Route.fromJson(routeMap as Map<String, dynamic>))
          .toList();

      print('RouteService: Loaded ${routes.length} routes from Firestore');
      return routes;

    } catch (e) {
      print('RouteService: Error loading routes from Firestore: $e');
      return [];
    }
  }

  /// ดึงข้อมูลสถิติการซิงค์
  Future<Map<String, dynamic>?> getSyncInfo() async {
    try {
      final doc = await _firestore
          .collection(_collectionName)
          .doc(_documentId)
          .get();

      if (!doc.exists) {
        return null;
      }

      final data = doc.data();
      if (data == null) {
        return null;
      }

      return {
        'last_sync': data['last_sync'] as Timestamp?,
        'total_routes': data['total_routes'] as int? ?? 0,
      };
    } catch (e) {
      print('RouteService: Error getting sync info: $e');
      return null;
    }
  }

  /// ลบข้อมูลเส้นทางทั้งหมด
  Future<void> clearAllRoutes() async {
    try {
      await _firestore
          .collection(_collectionName)
          .doc(_documentId)
          .update({
            _fieldName: FieldValue.delete(),
            'last_sync': FieldValue.delete(),
            'total_routes': 0,
          });

      print('RouteService: Cleared all routes from Firestore');
    } catch (e) {
      print('RouteService: Error clearing routes: $e');
      rethrow;
    }
  }

  /// ค้นหาเส้นทางตาม ms_code
  Future<Route?> findRouteByCode(String msCode) async {
    final routes = await getRoutesFromFirestore();
    try {
      return routes.firstWhere((route) => route.msCode == msCode);
    } catch (e) {
      return null;
    }
  }

  /// ค้นหาเส้นทางตามชื่อ (search)
  Future<List<Route>> searchRoutesByName(String searchTerm) async {
    final routes = await getRoutesFromFirestore();
    if (searchTerm.isEmpty) return routes;

    return routes.where((route) =>
        route.msName.toLowerCase().contains(searchTerm.toLowerCase()) ||
        route.msCode.toLowerCase().contains(searchTerm.toLowerCase())
    ).toList();
  }

  /// ตรวจสอบว่ามีข้อมูลเส้นทางใน Firestore หรือไม่
  Future<bool> hasRoutes() async {
    final routes = await getRoutesFromFirestore();
    return routes.isNotEmpty;
  }

  /// Stream สำหรับฟังการเปลี่ยนแปลงข้อมูลเส้นทาง
  Stream<List<Route>> watchRoutes() {
    return _firestore
        .collection(_collectionName)
        .doc(_documentId)
        .snapshots()
        .map((doc) {
          if (!doc.exists) return <Route>[];
          
          final data = doc.data();
          if (data == null || !data.containsKey(_fieldName)) {
            return <Route>[];
          }

          final List<dynamic> routesData = data[_fieldName] as List<dynamic>;
          return routesData
              .map((routeMap) => Route.fromJson(routeMap as Map<String, dynamic>))
              .toList();
        });
  }
}
