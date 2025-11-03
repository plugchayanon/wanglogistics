import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/work_transfer.dart';

class WorkTransferService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get current date key for Firebase organization
  String getCurrentDateKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  // สร้างการโอนงาน
  Future<String> createWorkTransfer({
    required String shipmentNo,
    required String fromUserId,
    required String fromUserName,
    required String toUserId,
    required String toUserName,
    required String memCode,
    required String memName,
    required String memAddress,
    required String routeCode,
    required String routeName,
    required String vehicleId,
    required String dataType,
    required String originalDateKey,
    required Map<String, dynamic> originalData,
    String? note,
  }) async {
    try {
      print('🔄 Creating work transfer for shipment: $shipmentNo');
      
      final transfer = WorkTransfer(
        id: '', // จะได้จาก Firestore
        shipmentNo: shipmentNo,
        fromUserId: fromUserId,
        fromUserName: fromUserName,
        toUserId: toUserId,
        toUserName: toUserName,
        memCode: memCode,
        memName: memName,
        memAddress: memAddress,
        routeCode: routeCode,
        routeName: routeName,
        vehicleId: vehicleId,
        dataType: dataType,
        status: 'pending',
        originalDateKey: originalDateKey,
        transferredAt: DateTime.now(),
        note: note,
        originalData: originalData,
      );

      // บันทึกลง Firestore: Logistics/work_transfers/{transferId}
      final docRef = await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .add(transfer.toFirestore());

      print('✅ Work transfer created with ID: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('❌ Error creating work transfer: $e');
      rethrow;
    }
  }

  // ดึงงานที่โอนมาให้ผู้ใช้ปัจจุบัน (รอการยอมรับ)
  Future<List<WorkTransfer>> getPendingTransfersForUser(String userId) async {
    try {
      print('🔍 Getting pending transfers for user: $userId');
      
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .where('toUserId', isEqualTo: userId)
          .where('status', isEqualTo: 'pending')
          .orderBy('transferredAt', descending: true)
          .get();

      final transfers = <WorkTransfer>[];
      for (final doc in querySnapshot.docs) {
        try {
          final transfer = WorkTransfer.fromFirestore(doc.data(), doc.id);
          transfers.add(transfer);
        } catch (e) {
          print('⚠️ Error parsing transfer ${doc.id}: $e');
        }
      }

      print('✅ Found ${transfers.length} pending transfers');
      return transfers;
    } catch (e) {
      print('❌ Error getting pending transfers: $e');
      return [];
    }
  }

  // ดึงงานที่โอนออกจากผู้ใช้ปัจจุบัน
  Future<List<WorkTransfer>> getOutgoingTransfersForUser(String userId) async {
    try {
      print('🔍 Getting outgoing transfers for user: $userId');
      
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .where('fromUserId', isEqualTo: userId)
          .orderBy('transferredAt', descending: true)
          .limit(50) // จำกัดจำนวน
          .get();

      final transfers = <WorkTransfer>[];
      for (final doc in querySnapshot.docs) {
        try {
          final transfer = WorkTransfer.fromFirestore(doc.data(), doc.id);
          transfers.add(transfer);
        } catch (e) {
          print('⚠️ Error parsing transfer ${doc.id}: $e');
        }
      }

      print('✅ Found ${transfers.length} outgoing transfers');
      return transfers;
    } catch (e) {
      print('❌ Error getting outgoing transfers: $e');
      return [];
    }
  }

  // ยอมรับการโอนงาน
  Future<void> acceptWorkTransfer(String transferId, String userId) async {
    try {
      print('✅ Accepting work transfer: $transferId by user: $userId');
      
      // อัปเดตสถานะการโอน
      await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .doc(transferId)
          .update({
        'status': 'accepted',
        'processedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // ดึงข้อมูลการโอน
      final transferDoc = await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .doc(transferId)
          .get();

      if (transferDoc.exists) {
        final transferData = transferDoc.data()!;
        final originalData = transferData['originalData'] as Map<String, dynamic>?;
        
        if (originalData != null) {
          // สร้างข้อมูล shipping ใหม่สำหรับผู้รับโอน
          await _createShippingFromTransfer(transferData, userId);
          
          // อัปเดตสถานะ pickup เดิมเป็น 'transferred'
          await _updatePickupStatusAfterTransfer(transferData);
        }
      }

      print('✅ Work transfer accepted successfully');
    } catch (e) {
      print('❌ Error accepting work transfer: $e');
      rethrow;
    }
  }

  // ปฏิเสธการโอนงาน
  Future<void> rejectWorkTransfer(String transferId, String userId, {String? reason}) async {
    try {
      print('❌ Rejecting work transfer: $transferId by user: $userId');
      
      await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .doc(transferId)
          .update({
        'status': 'rejected',
        'processedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'rejectionReason': reason,
      });

      print('✅ Work transfer rejected successfully');
    } catch (e) {
      print('❌ Error rejecting work transfer: $e');
      rethrow;
    }
  }

  // สร้างข้อมูล shipping จากการโอนงาน
  Future<void> _createShippingFromTransfer(Map<String, dynamic> transferData, String userId) async {
    try {
      final originalData = transferData['originalData'] as Map<String, dynamic>;
      final originalDateKey = transferData['originalDateKey'] as String;
      final routeCode = transferData['routeCode'] as String;
      final memCode = transferData['memCode'] as String;
      final dataType = transferData['dataType'] as String;

      // สร้างข้อมูล shipping ใหม่
      final shippingData = {
        ...originalData,
        'userId': userId, // เปลี่ยนเป็นผู้รับโอน
        'status': 'shipped',
        'transferredFrom': transferData['fromUserId'],
        'transferredAt': FieldValue.serverTimestamp(),
        'originalTransferId': transferData['id'] ?? '',
      };

      // บันทึกลง shipping collection
      final docId = '${memCode}_$dataType';
      await _firestore
          .collection('Logistics')
          .doc('shipping')
          .collection(userId)
          .doc(originalDateKey)
          .collection(routeCode)
          .doc(docId)
          .set(shippingData, SetOptions(merge: true));

      print('✅ Created shipping data for transferred work');
    } catch (e) {
      print('❌ Error creating shipping from transfer: $e');
      rethrow;
    }
  }

  // อัปเดตสถานะ pickup หลังการโอนงาน
  Future<void> _updatePickupStatusAfterTransfer(Map<String, dynamic> transferData) async {
    try {
      final originalDateKey = transferData['originalDateKey'] as String;
      final routeCode = transferData['routeCode'] as String;
      final memCode = transferData['memCode'] as String;
      final dataType = transferData['dataType'] as String;

      // อัปเดตสถานะใน pickup collection
      await _firestore
          .collection('Logistics')
          .doc('pickup')
          .collection(originalDateKey)
          .doc(dataType)
          .collection(routeCode)
          .doc(memCode)
          .update({
        'status': 'transferred',
        'transferredAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Updated pickup status to transferred');
    } catch (e) {
      print('❌ Error updating pickup status: $e');
      // ไม่ throw error เพราะไม่ใช่ critical
    }
  }

  // ดึงรายการพนักงานที่ใช้งานอยู่ (สำหรับเลือกผู้รับโอน)
  Future<List<Map<String, String>>> getActiveMembers() async {
    try {
      print('🔍 Getting active members for transfer');
      
      final querySnapshot = await _firestore
          .collection('members')
          .where('isActive', isEqualTo: true)
          .orderBy('name')
          .get();

      final members = <Map<String, String>>[];
      for (final doc in querySnapshot.docs) {
        try {
          final data = doc.data();
          members.add({
            'id': doc.id,
            'name': data['name']?.toString() ?? '',
            'role': data['role']?.toString() ?? 'user',
          });
        } catch (e) {
          print('⚠️ Error parsing member ${doc.id}: $e');
        }
      }

      print('✅ Found ${members.length} active members');
      return members;
    } catch (e) {
      print('❌ Error getting active members: $e');
      return [];
    }
  }

  // ตรวจสอบว่า shipment นี้ถูกโอนงานแล้วหรือไม่
  Future<bool> isShipmentTransferred(String shipmentNo) async {
    try {
      final querySnapshot = await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .where('shipmentNo', isEqualTo: shipmentNo)
          .where('status', whereIn: ['pending', 'accepted'])
          .limit(1)
          .get();

      return querySnapshot.docs.isNotEmpty;
    } catch (e) {
      print('❌ Error checking shipment transfer status: $e');
      return false;
    }
  }

  // ยกเลิกการโอนงาน (สำหรับผู้โอน)
  Future<void> cancelWorkTransfer(String transferId) async {
    try {
      print('🔄 Cancelling work transfer: $transferId');
      
      await _firestore
          .collection('Logistics')
          .doc('work_transfers')
          .collection('transfers')
          .doc(transferId)
          .update({
        'status': 'cancelled',
        'processedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Work transfer cancelled successfully');
    } catch (e) {
      print('❌ Error cancelling work transfer: $e');
      rethrow;
    }
  }
}