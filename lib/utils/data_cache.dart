import 'dart:async';
import '../models/pickup.dart';
import '../models/shipping_item.dart';

/// ระบบ cache สำหรับข้อมูล Firebase เพื่อลดการ query และเพิ่มความเร็ว
class DataCache {
  static final Map<String, CachedData<List<Pickup>>> _pickupCache = {};
  static final Map<String, CachedData<List<ShippingItem>>> _shippingCache = {};
  static const Duration cacheTimeout = Duration(minutes: 5);
  static const int maxCacheSize = 50; // จำกัดขนาด cache
  
  /// ดึงข้อมูล pickups จาก cache หรือ Firebase
  static Future<List<Pickup>> getCachedPickups(
    String cacheKey,
    Future<List<Pickup>> Function() fetchFunction,
  ) async {
    // ตรวจสอบ cache ที่มีอยู่
    final cached = _pickupCache[cacheKey];
    if (cached != null && !cached.isExpired) {
      print('📦 Cache hit for key: $cacheKey (${cached.data.length} items)');
      return cached.data;
    }
    
    print('🔄 Cache miss for key: $cacheKey, fetching from Firebase...');
    
    // โหลดข้อมูลใหม่จาก Firebase
    try {
      final data = await fetchFunction();
      
      // จำกัดขนาด cache
      if (_pickupCache.length >= maxCacheSize) {
        _clearOldestCache();
      }
      
      // เก็บข้อมูลใน cache
      _pickupCache[cacheKey] = CachedData(data, DateTime.now());
      print('💾 Cached ${data.length} items for key: $cacheKey');
      
      return data;
    } catch (e) {
      print('❌ Error fetching data for cache key $cacheKey: $e');
      rethrow;
    }
  }
  
  // ============================================================
  // SHIPPING CACHE METHODS
  // ============================================================
  
  /// ดึงข้อมูล shipping items จาก cache หรือ Firebase
  static Future<List<ShippingItem>> getCachedShippingItems(
    String cacheKey,
    Future<List<ShippingItem>> Function() fetchFunction,
  ) async {
    // ตรวจสอบ cache ที่มีอยู่
    final cached = _shippingCache[cacheKey];
    if (cached != null && !cached.isExpired) {
      print('📦 Shipping cache hit for key: $cacheKey (${cached.data.length} items)');
      print('   Cache age: ${cached.ageInSeconds}s');
      return cached.data;
    }
    
    print('🔄 Shipping cache miss for key: $cacheKey, fetching from Firebase...');
    
    // โหลดข้อมูลใหม่จาก Firebase
    try {
      final data = await fetchFunction();
      
      // จำกัดขนาด cache
      if (_shippingCache.length >= maxCacheSize) {
        _clearOldestShippingCache();
      }
      
      // เก็บข้อมูลใน cache
      _shippingCache[cacheKey] = CachedData(data, DateTime.now());
      print('💾 Cached ${data.length} shipping items for key: $cacheKey');
      
      return data;
    } catch (e) {
      print('❌ Error fetching shipping data for cache key $cacheKey: $e');
      rethrow;
    }
  }
  
  /// บันทึกข้อมูล shipping items ลง cache โดยตรง
  static void setCachedShippingItems(String cacheKey, List<ShippingItem> items) {
    // จำกัดขนาด cache
    if (_shippingCache.length >= maxCacheSize) {
      _clearOldestShippingCache();
    }
    
    _shippingCache[cacheKey] = CachedData(items, DateTime.now());
    print('� Set shipping cache for key: $cacheKey (${items.length} items)');
  }
  
  /// ลบ cache ของ shipping items
  static void invalidateShippingCache(String cacheKey) {
    _shippingCache.remove(cacheKey);
    print('�🗑️ Invalidated shipping cache for key: $cacheKey');
  }
  
  /// ลบ shipping cache ทั้งหมด
  static void clearAllShippingCache() {
    _shippingCache.clear();
    print('🗑️ Cleared all shipping cache');
  }
  
  /// ลบ shipping cache ที่เก่าที่สุด
  static void _clearOldestShippingCache() {
    if (_shippingCache.isEmpty) return;
    
    String? oldestKey;
    DateTime? oldestTime;
    
    for (final entry in _shippingCache.entries) {
      if (oldestTime == null || entry.value.timestamp.isBefore(oldestTime)) {
        oldestTime = entry.value.timestamp;
        oldestKey = entry.key;
      }
    }
    
    if (oldestKey != null) {
      _shippingCache.remove(oldestKey);
      print('🗑️ Removed oldest shipping cache entry: $oldestKey');
    }
  }
  
  // ============================================================
  // GENERAL CACHE METHODS
  // ============================================================
  
  /// ลบ cache เฉพาะ key (ทั้ง pickup และ shipping)
  static void invalidateCache(String cacheKey) {
    _pickupCache.remove(cacheKey);
    _shippingCache.remove(cacheKey);
    print('🗑️ Invalidated cache for key: $cacheKey');
  }
  
  /// ลบ cache ทั้งหมด
  static void clearAllCache() {
    _pickupCache.clear();
    _shippingCache.clear();
    print('🗑️ Cleared all cache (pickup + shipping)');
  }
  
  /// ลบ cache ที่เก่าที่สุด
  static void _clearOldestCache() {
    if (_pickupCache.isEmpty) return;
    
    String? oldestKey;
    DateTime? oldestTime;
    
    for (final entry in _pickupCache.entries) {
      if (oldestTime == null || entry.value.timestamp.isBefore(oldestTime)) {
        oldestTime = entry.value.timestamp;
        oldestKey = entry.key;
      }
    }
    
    if (oldestKey != null) {
      _pickupCache.remove(oldestKey);
      print('🗑️ Removed oldest cache entry: $oldestKey');
    }
  }
  
  /// ลบ cache ที่หมดอายุ
  static void cleanExpiredCache() {
    final expiredPickupKeys = <String>[];
    final expiredShippingKeys = <String>[];
    
    // ตรวจสอบ pickup cache
    for (final entry in _pickupCache.entries) {
      if (entry.value.isExpired) {
        expiredPickupKeys.add(entry.key);
      }
    }
    
    // ตรวจสอบ shipping cache
    for (final entry in _shippingCache.entries) {
      if (entry.value.isExpired) {
        expiredShippingKeys.add(entry.key);
      }
    }
    
    // ลบ expired entries
    for (final key in expiredPickupKeys) {
      _pickupCache.remove(key);
    }
    
    for (final key in expiredShippingKeys) {
      _shippingCache.remove(key);
    }
    
    if (expiredPickupKeys.isNotEmpty || expiredShippingKeys.isNotEmpty) {
      print('🗑️ Cleaned ${expiredPickupKeys.length} expired pickup cache entries');
      print('🗑️ Cleaned ${expiredShippingKeys.length} expired shipping cache entries');
    }
  }
  
  /// ลบ cache ตาม pattern
  static void invalidateCacheByPattern(String pattern) {
    final pickupKeysToRemove = _pickupCache.keys
        .where((key) => key.contains(pattern))
        .toList();
    
    final shippingKeysToRemove = _shippingCache.keys
        .where((key) => key.contains(pattern))
        .toList();
    
    for (final key in pickupKeysToRemove) {
      _pickupCache.remove(key);
    }
    
    for (final key in shippingKeysToRemove) {
      _shippingCache.remove(key);
    }
    
    final totalRemoved = pickupKeysToRemove.length + shippingKeysToRemove.length;
    if (totalRemoved > 0) {
      print('✅ Invalidated $totalRemoved cache entries matching pattern: $pattern');
      if (pickupKeysToRemove.isNotEmpty) {
        print('   - Pickup: ${pickupKeysToRemove.join(", ")}');
      }
      if (shippingKeysToRemove.isNotEmpty) {
        print('   - Shipping: ${shippingKeysToRemove.join(", ")}');
      }
    }
  }
  
  /// ตรวจสอบสถานะ cache
  static Map<String, dynamic> getCacheStatus() {
    final now = DateTime.now();
    final activePickupCaches = <String, int>{};
    final activeShippingCaches = <String, int>{};
    final expiredPickupCaches = <String>[];
    final expiredShippingCaches = <String>[];
    
    // ตรวจสอบ pickup cache
    for (final entry in _pickupCache.entries) {
      final age = now.difference(entry.value.timestamp).inMinutes;
      if (!entry.value.isExpired) {
        activePickupCaches[entry.key] = age;
      } else {
        expiredPickupCaches.add(entry.key);
      }
    }
    
    // ตรวจสอบ shipping cache
    for (final entry in _shippingCache.entries) {
      final age = now.difference(entry.value.timestamp).inMinutes;
      if (!entry.value.isExpired) {
        activeShippingCaches[entry.key] = age;
      } else {
        expiredShippingCaches.add(entry.key);
      }
    }
    
    return {
      'totalCaches': _pickupCache.length + _shippingCache.length,
      'pickupCaches': _pickupCache.length,
      'shippingCaches': _shippingCache.length,
      'activePickupCaches': activePickupCaches,
      'activeShippingCaches': activeShippingCaches,
      'expiredPickupCaches': expiredPickupCaches,
      'expiredShippingCaches': expiredShippingCaches,
    };
  }
  
  /// แสดงสถานะ cache
  static void printCacheStatus() {
    final status = getCacheStatus();
    print('📊 ═══════════════════════════════════════════════════');
    print('📊 CACHE STATUS');
    print('📊 Total cache entries: ${status['totalCaches']}');
    print('📊   - Pickup caches: ${status['pickupCaches']}');
    print('📊   - Shipping caches: ${status['shippingCaches']}');
    
    final activePickup = status['activePickupCaches'] as Map<String, int>;
    final activeShipping = status['activeShippingCaches'] as Map<String, int>;
    print('📊 Active caches: ${activePickup.length + activeShipping.length}');
    
    final expiredPickup = status['expiredPickupCaches'] as List<String>;
    final expiredShipping = status['expiredShippingCaches'] as List<String>;
    print('📊 Expired caches: ${expiredPickup.length + expiredShipping.length}');
    
    if (activePickup.isNotEmpty) {
      print('📊 Active pickup caches:');
      activePickup.forEach((key, age) {
        print('   - $key: ${age}m old');
      });
    }
    
    if (activeShipping.isNotEmpty) {
      print('📊 Active shipping caches:');
      activeShipping.forEach((key, age) {
        print('   - $key: ${age}m old');
      });
    }
    
    if (expiredPickup.isNotEmpty) {
      print('📊 Expired pickup caches: ${expiredPickup.join(", ")}');
    }
    
    if (expiredShipping.isNotEmpty) {
      print('📊 Expired shipping caches: ${expiredShipping.join(", ")}');
    }
    print('📊 ═══════════════════════════════════════════════════');
  }
  
  /// สถิติ cache
  static Map<String, dynamic> getCacheStats() {
    final stats = <String, dynamic>{};
    
    // Pickup cache stats
    stats['pickup'] = {
      'totalCached': _pickupCache.length,
      'expiredCount': _pickupCache.values.where((v) => v.isExpired).length,
      'validCount': _pickupCache.length - _pickupCache.values.where((v) => v.isExpired).length,
    };
    
    // Shipping cache stats
    stats['shipping'] = {
      'totalCached': _shippingCache.length,
      'expiredCount': _shippingCache.values.where((v) => v.isExpired).length,
      'validCount': _shippingCache.length - _shippingCache.values.where((v) => v.isExpired).length,
    };
    
    // General stats
    stats['maxSize'] = maxCacheSize;
    stats['timeoutMinutes'] = cacheTimeout.inMinutes;
    stats['totalItems'] = _pickupCache.length + _shippingCache.length;
    
    return stats;
  }
}

/// คลาสสำหรับเก็บข้อมูลใน cache พร้อม timestamp
class CachedData<T> {
  final T data;
  final DateTime timestamp;
  
  CachedData(this.data, this.timestamp);
  
  /// ตรวจสอบว่าข้อมูลหมดอายุหรือไม่
  bool get isExpired {
    return DateTime.now().difference(timestamp) > DataCache.cacheTimeout;
  }
  
  /// อายุของข้อมูลใน cache (วินาที)
  int get ageInSeconds {
    return DateTime.now().difference(timestamp).inSeconds;
  }
}