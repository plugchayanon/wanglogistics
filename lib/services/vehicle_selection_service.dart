import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class VehicleSelectionService {
  static const String _selectedVehicleKey = 'selected_vehicle';
  static const String _selectedRouteKey = 'selected_route';
  static const String _selectedSubRoute1Key = 'selected_sub_route_1';
  static const String _selectedSubRoute2Key = 'selected_sub_route_2';
  static const String _selectedSubRoute3Key = 'selected_sub_route_3';
  static const String _userIdKey = 'user_id';
  
  // Callback functions สำหรับแจ้งเตือนการเปลี่ยนแปลง
  static final List<Function()> _changeListeners = [];
  
  // เพิ่ม listener สำหรับการเปลี่ยนแปลง
  static void addChangeListener(Function() listener) {
    if (!_changeListeners.contains(listener)) {
      _changeListeners.add(listener);
    }
  }
  
  // ลบ listener
  static void removeChangeListener(Function() listener) {
    _changeListeners.remove(listener);
  }
  
  // แจ้งเตือน listeners ทั้งหมด
  static void _notifyListeners() {
    for (final listener in _changeListeners) {
      try {
        listener();
      } catch (e) {
        print('VehicleSelectionService: Error in listener: $e');
      }
    }
  }

  // บันทึกการเลือกรถและเส้นทาง
  Future<void> saveSelection({
    required String userId,
    required String vehicleId,
    required String routeName,
    String? routeCode,
    String? subRoute1,
    String? subRoute1Code,
    String? subRoute2,
    String? subRoute2Code,
    String? subRoute3,
    String? subRoute3Code,
  }) async {
    try {
      // ✅ 1. บันทึกลง Firebase Firestore (สำหรับให้พนักงานคนอื่นดูได้)
      try {
        await FirebaseFirestore.instance
            .collection('vehicle_selections')
            .doc(userId)
            .set({
          'userId': userId,
          'vehicleId': vehicleId,
          'routeName': routeName,
          'routeCode': routeCode ?? (routeName.contains(' - ') ? routeName.split(' - ')[0] : routeName),
          'subRoute1': subRoute1,
          'subRoute1Code': subRoute1Code ?? (subRoute1?.contains(' - ') == true ? subRoute1!.split(' - ')[0] : subRoute1),
          'subRoute2': subRoute2,
          'subRoute2Code': subRoute2Code ?? (subRoute2?.contains(' - ') == true ? subRoute2!.split(' - ')[0] : subRoute2),
          'subRoute3': subRoute3,
          'subRoute3Code': subRoute3Code ?? (subRoute3?.contains(' - ') == true ? subRoute3!.split(' - ')[0] : subRoute3),
          'timestamp': FieldValue.serverTimestamp(),
          'isActive': true,
          'lastUpdated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)).timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            throw TimeoutException('Firebase write timeout');
          },
        );
        
        print('✅ Saved to Firebase vehicle_selections: $userId');
      } catch (firebaseError) {
        print('⚠️ Firebase save failed (will continue with local save): $firebaseError');
        // ไม่ throw error เพื่อให้บันทึก local ได้ต่อ
      }
      
      // ✅ 2. บันทึกลง SharedPreferences (สำหรับ local cache)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${_selectedVehicleKey}_$userId', vehicleId);
      await prefs.setString('${_selectedRouteKey}_$userId', routeName);
      
      // เก็บ route code แยกต่างหากสำหรับ API
      if (routeCode != null) {
        await prefs.setString('${_selectedRouteKey}_code_$userId', routeCode);
      }
      
      // บันทึกเส้นทางรอง
      if (subRoute1 != null) {
        await prefs.setString('${_selectedSubRoute1Key}_$userId', subRoute1);
        if (subRoute1Code != null) {
          await prefs.setString('${_selectedSubRoute1Key}_code_$userId', subRoute1Code);
        }
      } else {
        await prefs.remove('${_selectedSubRoute1Key}_$userId');
        await prefs.remove('${_selectedSubRoute1Key}_code_$userId');
      }
      
      if (subRoute2 != null) {
        await prefs.setString('${_selectedSubRoute2Key}_$userId', subRoute2);
        if (subRoute2Code != null) {
          await prefs.setString('${_selectedSubRoute2Key}_code_$userId', subRoute2Code);
        }
      } else {
        await prefs.remove('${_selectedSubRoute2Key}_$userId');
        await prefs.remove('${_selectedSubRoute2Key}_code_$userId');
      }
      
      if (subRoute3 != null) {
        await prefs.setString('${_selectedSubRoute3Key}_$userId', subRoute3);
        if (subRoute3Code != null) {
          await prefs.setString('${_selectedSubRoute3Key}_code_$userId', subRoute3Code);
        }
      } else {
        await prefs.remove('${_selectedSubRoute3Key}_$userId');
        await prefs.remove('${_selectedSubRoute3Key}_code_$userId');
      }
      
      await prefs.setString(_userIdKey, userId);
      
      print('✅ Saved to SharedPreferences: $userId');
      print('VehicleSelectionService: vehicle=$vehicleId, route=$routeName, routeCode=$routeCode');
      print('Sub routes: $subRoute1 ($subRoute1Code), $subRoute2 ($subRoute2Code), $subRoute3 ($subRoute3Code)');
      
      // แจ้งเตือน listeners ทั้งหมด
      _notifyListeners();
    } catch (e) {
      print('❌ VehicleSelectionService: Error saving selection: $e');
      throw Exception('ไม่สามารถบันทึกการเลือกรถได้: $e');
    }
  }

  // ดึงข้อมูลรถที่เลือกสำหรับ user
  Future<String?> getSelectedVehicle(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('${_selectedVehicleKey}_$userId');
    } catch (e) {
      print('VehicleSelectionService: Error getting selected vehicle: $e');
      return null;
    }
  }

  // ดึงข้อมูลเส้นทางที่เลือกสำหรับ user
  Future<String?> getSelectedRoute(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('${_selectedRouteKey}_$userId');
    } catch (e) {
      print('VehicleSelectionService: Error getting selected route: $e');
      return null;
    }
  }

  // ดึงข้อมูล route code ที่เลือกสำหรับ user (สำหรับ API)
  Future<String?> getSelectedRouteCode(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString('${_selectedRouteKey}_code_$userId');
      
      // ถ้าไม่มี route code ให้พยายามแยกจาก route name
      if (code == null) {
        final routeName = prefs.getString('${_selectedRouteKey}_$userId');
        if (routeName != null && routeName.contains(' - ')) {
          return routeName.split(' - ')[0];
        }
        return routeName;
      }
      
      return code;
    } catch (e) {
      print('VehicleSelectionService: Error getting selected route code: $e');
      return null;
    }
  }

  // ดึงข้อมูลการเลือกทั้งหมดสำหรับ user
  Future<Map<String, String?>> getSelection(String userId) async {
    try {
      final vehicle = await getSelectedVehicle(userId);
      final route = await getSelectedRoute(userId);
      
      return {
        'vehicle': vehicle,
        'route': route,
      };
    } catch (e) {
      print('VehicleSelectionService: Error getting selection: $e');
      return {
        'vehicle': null,
        'route': null,
      };
    }
  }

  // ดึงข้อมูลเส้นทางรอง 1
  Future<String?> getSelectedSubRoute1(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('${_selectedSubRoute1Key}_$userId');
    } catch (e) {
      print('VehicleSelectionService: Error getting selected sub route 1: $e');
      return null;
    }
  }

  // ดึงข้อมูลเส้นทางรอง 2
  Future<String?> getSelectedSubRoute2(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('${_selectedSubRoute2Key}_$userId');
    } catch (e) {
      print('VehicleSelectionService: Error getting selected sub route 2: $e');
      return null;
    }
  }

  // ดึงข้อมูลเส้นทางรอง 3
  Future<String?> getSelectedSubRoute3(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('${_selectedSubRoute3Key}_$userId');
    } catch (e) {
      print('VehicleSelectionService: Error getting selected sub route 3: $e');
      return null;
    }
  }

  // ดึงข้อมูล route code สำหรับเส้นทางรอง 1
  Future<String?> getSelectedSubRoute1Code(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString('${_selectedSubRoute1Key}_code_$userId');
      
      if (code == null) {
        final routeName = prefs.getString('${_selectedSubRoute1Key}_$userId');
        if (routeName != null && routeName.contains(' - ')) {
          return routeName.split(' - ')[0];
        }
        return routeName;
      }
      
      return code;
    } catch (e) {
      print('VehicleSelectionService: Error getting selected sub route 1 code: $e');
      return null;
    }
  }

  // ดึงข้อมูล route code สำหรับเส้นทางรอง 2
  Future<String?> getSelectedSubRoute2Code(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString('${_selectedSubRoute2Key}_code_$userId');
      
      if (code == null) {
        final routeName = prefs.getString('${_selectedSubRoute2Key}_$userId');
        if (routeName != null && routeName.contains(' - ')) {
          return routeName.split(' - ')[0];
        }
        return routeName;
      }
      
      return code;
    } catch (e) {
      print('VehicleSelectionService: Error getting selected sub route 2 code: $e');
      return null;
    }
  }

  // ดึงข้อมูล route code สำหรับเส้นทางรอง 3
  Future<String?> getSelectedSubRoute3Code(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString('${_selectedSubRoute3Key}_code_$userId');
      
      if (code == null) {
        final routeName = prefs.getString('${_selectedSubRoute3Key}_$userId');
        if (routeName != null && routeName.contains(' - ')) {
          return routeName.split(' - ')[0];
        }
        return routeName;
      }
      
      return code;
    } catch (e) {
      print('VehicleSelectionService: Error getting selected sub route 3 code: $e');
      return null;
    }
  }

  // ดึงข้อมูลการเลือกทั้งหมดรวมเส้นทางรอง
  Future<Map<String, String?>> getAllSelections(String userId) async {
    try {
      final vehicle = await getSelectedVehicle(userId);
      final route = await getSelectedRoute(userId);
      final routeCode = await getSelectedRouteCode(userId);
      final subRoute1 = await getSelectedSubRoute1(userId);
      final subRoute1Code = await getSelectedSubRoute1Code(userId);
      final subRoute2 = await getSelectedSubRoute2(userId);
      final subRoute2Code = await getSelectedSubRoute2Code(userId);
      final subRoute3 = await getSelectedSubRoute3(userId);
      final subRoute3Code = await getSelectedSubRoute3Code(userId);
      
      return {
        'vehicle': vehicle,
        'route': route,
        'routeCode': routeCode,
        'subRoute1': subRoute1,
        'subRoute1Code': subRoute1Code,
        'subRoute2': subRoute2,
        'subRoute2Code': subRoute2Code,
        'subRoute3': subRoute3,
        'subRoute3Code': subRoute3Code,
      };
    } catch (e) {
      print('VehicleSelectionService: Error getting all selections: $e');
      return {
        'vehicle': null,
        'route': null,
        'routeCode': null,
        'subRoute1': null,
        'subRoute1Code': null,
        'subRoute2': null,
        'subRoute2Code': null,
        'subRoute3': null,
        'subRoute3Code': null,
      };
    }
  }

  // ล้างข้อมูลการเลือกสำหรับ user
  Future<void> clearSelection(String userId) async {
    try {
      // ✅ 1. ลบข้อมูลจาก Firebase
      try {
        await FirebaseFirestore.instance
            .collection('vehicle_selections')
            .doc(userId)
            .delete()
            .timeout(
              const Duration(seconds: 5),
              onTimeout: () {
                throw TimeoutException('Firebase delete timeout');
              },
            );
        
        print('✅ Deleted from Firebase vehicle_selections: $userId');
      } catch (firebaseError) {
        print('⚠️ Firebase delete failed (will continue with local clear): $firebaseError');
        // ไม่ throw error เพื่อให้ลบ local ได้ต่อ
      }
      
      // ✅ 2. ลบข้อมูลจาก SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      
      // ล้างข้อมูลทั้งหมดที่เกี่ยวข้องกับ user นี้
      final keysToRemove = [
        '${_selectedVehicleKey}_$userId',
        '${_selectedRouteKey}_$userId',
        '${_selectedRouteKey}_code_$userId',
        '${_selectedSubRoute1Key}_$userId',
        '${_selectedSubRoute1Key}_code_$userId',
        '${_selectedSubRoute2Key}_$userId',
        '${_selectedSubRoute2Key}_code_$userId',
        '${_selectedSubRoute3Key}_$userId',
        '${_selectedSubRoute3Key}_code_$userId',
      ];
      
      // ล้างทีละ key และตรวจสอบผลลัพธ์
      for (final key in keysToRemove) {
        await prefs.remove(key);
      }
      
      print('✅ Cleared from SharedPreferences: $userId');
      print('VehicleSelectionService: Successfully cleared all selection data for user $userId');
      
      // แจ้งเตือน listeners ทั้งหมดทันที
      _notifyListeners();
    } catch (e) {
      print('❌ VehicleSelectionService: Error clearing selection: $e');
      rethrow; // ส่ง error ต่อเพื่อให้ UI จัดการ
    }
  }

  // ดึงรายการ route codes ทั้งหมดที่เลือกสำหรับ API
  Future<List<String>> getAllSelectedRouteCodes(String userId) async {
    try {
      final List<String> routeCodes = [];
      
      // เพิ่ม main route code
      final mainRouteCode = await getSelectedRouteCode(userId);
      if (mainRouteCode != null && mainRouteCode.isNotEmpty) {
        routeCodes.add(mainRouteCode);
      }
      
      // เพิ่ม sub route codes
      final subRoute1Code = await getSelectedSubRoute1Code(userId);
      if (subRoute1Code != null && subRoute1Code.isNotEmpty) {
        routeCodes.add(subRoute1Code);
      }
      
      final subRoute2Code = await getSelectedSubRoute2Code(userId);
      if (subRoute2Code != null && subRoute2Code.isNotEmpty) {
        routeCodes.add(subRoute2Code);
      }
      
      final subRoute3Code = await getSelectedSubRoute3Code(userId);
      if (subRoute3Code != null && subRoute3Code.isNotEmpty) {
        routeCodes.add(subRoute3Code);
      }
      
      return routeCodes;
    } catch (e) {
      print('VehicleSelectionService: Error getting all route codes: $e');
      return [];
    }
  }

  // ดึงรายการเส้นทางทั้งหมดที่เลือก (ชื่อเต็ม)
  Future<List<String>> getAllSelectedRoutes(String userId) async {
    try {
      final List<String> routes = [];
      
      // เพิ่ม main route
      final mainRoute = await getSelectedRoute(userId);
      if (mainRoute != null && mainRoute.isNotEmpty) {
        routes.add(mainRoute);
      }
      
      // เพิ่ม sub routes
      final subRoute1 = await getSelectedSubRoute1(userId);
      if (subRoute1 != null && subRoute1.isNotEmpty) {
        routes.add(subRoute1);
      }
      
      final subRoute2 = await getSelectedSubRoute2(userId);
      if (subRoute2 != null && subRoute2.isNotEmpty) {
        routes.add(subRoute2);
      }
      
      final subRoute3 = await getSelectedSubRoute3(userId);
      if (subRoute3 != null && subRoute3.isNotEmpty) {
        routes.add(subRoute3);
      }
      
      return routes;
    } catch (e) {
      print('VehicleSelectionService: Error getting all routes: $e');
      return [];
    }
  }

  // ตรวจสอบว่า user มีการเลือกรถแล้วหรือไม่
  Future<bool> hasSelection(String userId) async {
    try {
      final vehicle = await getSelectedVehicle(userId);
      return vehicle != null && vehicle.isNotEmpty;
    } catch (e) {
      print('VehicleSelectionService: Error checking selection: $e');
      return false;
    }
  }

  // ตรวจสอบว่าการล้างข้อมูลสมบูรณ์หรือไม่
  Future<bool> isSelectionCleared(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // ตรวจสอบว่าไม่มี key ไหนเหลืออยู่เลย
      final keysToCheck = [
        '${_selectedVehicleKey}_$userId',
        '${_selectedRouteKey}_$userId',
        '${_selectedRouteKey}_code_$userId',
        '${_selectedSubRoute1Key}_$userId',
        '${_selectedSubRoute1Key}_code_$userId',
        '${_selectedSubRoute2Key}_$userId',
        '${_selectedSubRoute2Key}_code_$userId',
        '${_selectedSubRoute3Key}_$userId',
        '${_selectedSubRoute3Key}_code_$userId',
      ];
      
      for (final key in keysToCheck) {
        final value = prefs.getString(key);
        if (value != null && value.isNotEmpty) {
          print('VehicleSelectionService: Found remaining data in key: $key = $value');
          return false;
        }
      }
      
      print('VehicleSelectionService: Selection successfully cleared for user $userId');
      return true;
    } catch (e) {
      print('VehicleSelectionService: Error checking if selection is cleared: $e');
      return false;
    }
  }
}
