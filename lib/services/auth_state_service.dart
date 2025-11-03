import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import '../models/member.dart';
import 'firebase_auth_service.dart';

class AuthStateService {
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _userIdKey = 'user_id';
  static const String _userPasswordKey = 'user_password';
  static const String _userRoleKey = 'user_role';
  static const String _lastLoginKey = 'last_login';
  static const String _createdAtKey = 'created_at';

  final FirebaseAuthService _firebaseAuthService = FirebaseAuthService();

  // บันทึกสถานะการล็อกอิน
  Future<void> saveLoginState(Member member) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_isLoggedInKey, true);
      await prefs.setString(_userIdKey, member.id);
      await prefs.setString(_userPasswordKey, member.password);
      await prefs.setString(_userRoleKey, member.role.toString());
      await prefs.setString(_lastLoginKey, member.lastLogin?.toIso8601String() ?? '');
      await prefs.setString(_createdAtKey, member.createdAt.toIso8601String());
      
      debugPrint('Login state saved for user: ${member.id}');
    } catch (e) {
      debugPrint('Error saving login state: $e');
    }
  }

  // ตรวจสอบสถานะการล็อกอิน
  Future<bool> isLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_isLoggedInKey) ?? false;
    } catch (e) {
      debugPrint('Error checking login state: $e');
      return false;
    }
  }

  // ดึงข้อมูลผู้ใช้ที่บันทึกไว้
  Future<Member?> getSavedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool(_isLoggedInKey) ?? false;
      
      if (!isLoggedIn) return null;

      final userId = prefs.getString(_userIdKey);
      final userPassword = prefs.getString(_userPasswordKey);
      final userRoleStr = prefs.getString(_userRoleKey);
      final lastLoginStr = prefs.getString(_lastLoginKey);
      final createdAtStr = prefs.getString(_createdAtKey);

      if (userId == null || userPassword == null || userRoleStr == null || createdAtStr == null) {
        return null;
      }

      final userRole = UserRole.values.firstWhere(
        (e) => e.toString() == userRoleStr,
        orElse: () => UserRole.user,
      );

      final member = Member(
        id: userId,
        password: userPassword,
        role: userRole,
        createdAt: DateTime.parse(createdAtStr),
        lastLogin: (lastLoginStr != null && lastLoginStr.isNotEmpty) 
            ? DateTime.parse(lastLoginStr) 
            : null,
      );

      debugPrint('Retrieved saved user: ${member.id}');
      return member;
    } catch (e) {
      debugPrint('Error getting saved user: $e');
      return null;
    }
  }

  // ตรวจสอบและ refresh ข้อมูลผู้ใช้จาก Firebase
  Future<Member?> validateAndRefreshUser() async {
    try {
      final savedUser = await getSavedUser();
      if (savedUser == null) return null;

      // ตรวจสอบข้อมูลกับ Firebase
      final freshMember = await _firebaseAuthService.login(
        savedUser.id,
        savedUser.password,
      );

      if (freshMember != null) {
        // อัพเดทข้อมูลล่าสุด
        await saveLoginState(freshMember);
        debugPrint('User data refreshed successfully');
        return freshMember;
      } else {
        // ถ้าข้อมูลไม่ถูกต้อง ให้ logout
        await logout();
        debugPrint('Invalid saved credentials, logged out');
        return null;
      }
    } catch (e) {
      debugPrint('Error validating user: $e');
      // ในกรณีที่มี error ให้ใช้ข้อมูลที่บันทึกไว้
      return await getSavedUser();
    }
  }

  // ล็อกเอาท์
  Future<void> logout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_isLoggedInKey);
      await prefs.remove(_userIdKey);
      await prefs.remove(_userPasswordKey);
      await prefs.remove(_userRoleKey);
      await prefs.remove(_lastLoginKey);
      await prefs.remove(_createdAtKey);
      
      debugPrint('User logged out, all data cleared');
    } catch (e) {
      debugPrint('Error during logout: $e');
    }
  }

  // ล้างข้อมูลทั้งหมด
  Future<void> clearAllData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      debugPrint('All SharedPreferences data cleared');
    } catch (e) {
      debugPrint('Error clearing all data: $e');
    }
  }

  // ตรวจสอบว่าต้องการ auto login หรือไม่
  Future<bool> shouldAutoLogin() async {
    final isLoggedIn = await this.isLoggedIn();
    if (!isLoggedIn) return false;

    final savedUser = await getSavedUser();
    if (savedUser == null) return false;

    // ตรวจสอบว่าล็อกอินล่าสุดเมื่อไหร่ (ถ้าเกิน 30 วันให้ logout อัตโนมัติ)
    if (savedUser.lastLogin != null) {
      final daysSinceLastLogin = DateTime.now().difference(savedUser.lastLogin!).inDays;
      if (daysSinceLastLogin > 30) {
        await logout();
        debugPrint('Auto logout due to 30 days inactivity');
        return false;
      }
    }

    return true;
  }
}
