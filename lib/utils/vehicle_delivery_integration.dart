// Example integration for Vehicle Delivery System
// เพิ่มลงใน user_main_screen.dart หรือ navigation menu

import 'package:flutter/material.dart';
import '../app_exports.dart';

class VehicleDeliveryIntegration {
  
  // เพิ่มการนำทางไปยังระบบรับ-ส่งรถ
  static void navigateToVehicleDelivery(BuildContext context, Member member) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VehicleDeliveryScreen(member: member),
      ),
    );
  }

  // ลบการนำทางไปหน้าทดสอบออกแล้วเพื่อประสิทธิภาพ

  // Widget สำหรับเพิ่มลงใน menu หรือ drawer
  static Widget buildVehicleDeliveryMenuItem({
    required BuildContext context,
    required Member member,
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Icon(
        Icons.local_shipping,
        color: Colors.orange,
      ),
      title: Text(
        'รับ-ส่งรถ',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        'ระบบรับ-ส่งรถพร้อม GPS',
        style: TextStyle(
          color: Colors.white.withOpacity(0.7),
          fontSize: 12,
        ),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        color: Colors.white.withOpacity(0.6),
        size: 16,
      ),
      onTap: onTap ?? () => navigateToVehicleDelivery(context, member),
    );
  }

  // Widget สำหรับปุ่มด่วนในหน้าหลัก
  static Widget buildQuickAccessButton({
    required BuildContext context,
    required Member member,
  }) {
    return GlassContainer(
      child: InkWell(
        onTap: () => navigateToVehicleDelivery(context, member),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_shipping,
                size: 48,
                color: Colors.orange,
              ),
              const SizedBox(height: 12),
              Text(
                'รับ-ส่งรถ',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'บันทึกการรับ-ส่งรถ',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Check if user has permission to access vehicle delivery
  static bool canAccessVehicleDelivery(Member member) {
    return member.role == UserRole.user;
  }

  // Get status message for display
  static String getAccessStatusMessage(Member member) {
    if (canAccessVehicleDelivery(member)) {
      return 'สามารถใช้งานระบบรับ-ส่งรถได้';
    } else {
      return 'ระบบรับ-ส่งรถสำหรับพนักงานเท่านั้น';
    }
  }
}

// Example usage in app_drawer.dart or main navigation:
/*
// เพิ่มในรายการ menu
VehicleDeliveryIntegration.buildVehicleDeliveryMenuItem(
  context: context,
  member: currentMember,
),

// หรือเพิ่มเป็นปุ่มด่วน
VehicleDeliveryIntegration.buildQuickAccessButton(
  context: context,
  member: currentMember,
),

// หรือใช้การนำทางแบบตรง
VehicleDeliveryIntegration.navigateToVehicleDelivery(context, currentMember);
*/