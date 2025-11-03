import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/qc_item.dart';

/// Service สำหรับดึงข้อมูล QC จาก API
class QcService {
  static const String _baseUrl = 'https://www.wangpharma.com/API/1061/pick-qc.php';
  
  // Cache สำหรับลดการเรียก API
  static final Map<String, _CacheEntry> _cache = {};
  static const Duration _cacheDuration = Duration(minutes: 5);

  /// ดึงข้อมูล QC ตามเส้นทาง
  /// 
  /// [route] - เส้นทางที่ต้องการค้นหา (เช่น "L1-1")
  /// [forceRefresh] - บังคับให้ดึงข้อมูลใหม่ทันทีโดยไม่ใช้ cache
  Future<List<QcItem>> fetchQcItems({
    required String route,
    bool forceRefresh = false,
  }) async {
    try {
      // ตรวจสอบ cache ก่อน (ถ้าไม่ได้ force refresh)
      if (!forceRefresh && _cache.containsKey(route)) {
        final cacheEntry = _cache[route]!;
        if (DateTime.now().difference(cacheEntry.timestamp) < _cacheDuration) {
          print('QcService: Using cached data for route: $route');
          return cacheEntry.data;
        } else {
          print('QcService: Cache expired for route: $route');
          _cache.remove(route);
        }
      }

      print('QcService: Fetching data from API for route: $route');
      
      // สร้าง URL พร้อม query parameter
      final url = Uri.parse('$_baseUrl?route=$route');
      
      // เรียก API
      final response = await http.get(
        url,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json; charset=UTF-8',
        },
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('การเชื่อมต่อหมดเวลา กรุณาลองใหม่อีกครั้ง');
        },
      );

      print('QcService: Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        // แปลง response เป็น UTF-8
        final decodedBody = utf8.decode(response.bodyBytes);
        final List<dynamic> jsonList = json.decode(decodedBody);
        
        print('QcService: Received ${jsonList.length} items');
        
        // แปลง JSON เป็น List<QcItem>
        final items = jsonList
            .map((json) => QcItem.fromJson(json as Map<String, dynamic>))
            .toList();

        // บันทึกลง cache
        _cache[route] = _CacheEntry(
          data: items,
          timestamp: DateTime.now(),
        );

        return items;
      } else {
        throw Exception('ไม่สามารถดึงข้อมูลได้');
      }
    } catch (e) {
      print('QcService: Error fetching data: $e');
      
      // ถ้า error และมี cache เก่า ให้ใช้ cache เก่าแทน
      if (_cache.containsKey(route)) {
        print('QcService: Using old cache due to error');
        return _cache[route]!.data;
      }
      
      rethrow;
    }
  }

  /// ล้าง cache ทั้งหมด
  void clearCache() {
    print('QcService: Clearing all cache');
    _cache.clear();
  }

  /// ล้าง cache ของเส้นทางเฉพาะ
  void clearCacheForRoute(String route) {
    print('QcService: Clearing cache for route: $route');
    _cache.remove(route);
  }

  /// ตรวจสอบว่ามี cache หรือไม่
  bool hasCacheForRoute(String route) {
    if (!_cache.containsKey(route)) return false;
    final cacheEntry = _cache[route]!;
    return DateTime.now().difference(cacheEntry.timestamp) < _cacheDuration;
  }
}

/// Entry สำหรับเก็บข้อมูลใน cache
class _CacheEntry {
  final List<QcItem> data;
  final DateTime timestamp;

  _CacheEntry({
    required this.data,
    required this.timestamp,
  });
}
