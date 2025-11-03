import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/member.dart';

class FirebaseAuthService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _collection = 'member';

  // ล็อกอิน
  Future<Member?> login(String id, String password) async {
    try {
      debugPrint('Attempting login for ID: $id');
      
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .where('id', isEqualTo: id)
          .where('password', isEqualTo: password)
          .limit(1)
          .get();

      debugPrint('Query completed. Found ${querySnapshot.docs.length} documents');

      if (querySnapshot.docs.isNotEmpty) {
        final memberData = querySnapshot.docs.first.data();
        debugPrint('Member data: $memberData');
        final member = Member.fromMap(memberData);
        
        // อัพเดท last login
        await _updateLastLogin(id);
        
        return member.copyWith(lastLogin: DateTime.now());
      }
      debugPrint('No matching member found');
      return null;
    } catch (e) {
      debugPrint('Login error: $e');
      throw Exception('เกิดข้อผิดพลาดในการล็อกอิน: $e');
    }
  }

  // สมัครสมาชิก (เฉพาะ Admin เท่านั้นที่สามารถสร้างได้)
  Future<bool> register(String id, String password, UserRole role) async {
    try {
      debugPrint('Attempting registration for ID: $id, Role: $role');
      
      // ตรวจสอบว่า ID นี้มีอยู่แล้วหรือไม่
      final existingMember = await _getMemberById(id);
      if (existingMember != null) {
        throw Exception('ID นี้มีอยู่ในระบบแล้ว');
      }

      // สร้างสมาชิกใหม่
      final newMember = Member(
        id: id,
        password: password,
        role: role,
        createdAt: DateTime.now(),
      );

      debugPrint('Creating new member: ${newMember.toMap()}');

      await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .doc(id)
          .set(newMember.toMap());

      debugPrint('Member registration successful');
      return true;
    } catch (e) {
      debugPrint('Registration error: $e');
      throw Exception('เกิดข้อผิดพลาดในการสมัครสมาชิก: $e');
    }
  }

  // ตรวจสอบว่า ID มีอยู่แล้วหรือไม่
  Future<Member?> _getMemberById(String id) async {
    try {
      final doc = await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .doc(id)
          .get();

      if (doc.exists) {
        return Member.fromMap(doc.data()!);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // อัพเดท last login
  Future<void> _updateLastLogin(String id) async {
    try {
      await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .doc(id)
          .update({
        'lastLogin': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      // ไม่จำเป็นต้อง throw error สำหรับการอัพเดท last login
      debugPrint('Error updating last login: $e');
    }
  }

  // ดึงข้อมูลสมาชิกทั้งหมด (เฉพาะ Admin)
  Future<List<Member>> getAllMembers() async {
    try {
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => Member.fromMap(doc.data()))
          .toList();
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลสมาชิก: $e');
    }
  }

  // ลบสมาชิก (เฉพาะ Admin)
  Future<bool> deleteMember(String id) async {
    try {
      await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .doc(id)
          .delete();
      return true;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการลบสมาชิก: $e');
    }
  }

  // อัพเดทข้อมูลสมาชิก (เฉพาะ Admin)
  Future<bool> updateMember(Member member) async {
    try {
      await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .doc(member.id)
          .update(member.toMap());
      return true;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัพเดทข้อมูลสมาชิก: $e');
    }
  }

  // เปลี่ยนรหัสผ่าน
  Future<bool> changePassword(String id, String currentPassword, String newPassword) async {
    try {
      // ตรวจสอบรหัสผ่านปัจจุบัน
      final member = await login(id, currentPassword);
      if (member == null) {
        throw Exception('รหัสผ่านปัจจุบันไม่ถูกต้อง');
      }

      // อัพเดทรหัสผ่านใหม่
      await _firestore
          .collection('Logistics')
          .doc('members')
          .collection(_collection)
          .doc(id)
          .update({'password': newPassword});

      return true;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการเปลี่ยนรหัสผ่าน: $e');
    }
  }
}
