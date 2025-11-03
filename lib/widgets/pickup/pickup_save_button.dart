import 'package:flutter/material.dart';
import '../../models/pickup.dart';

/// Widget สำหรับปุ่มบันทึกข้อมูลการขึ้นของ
class PickupSaveButtonWidget extends StatelessWidget {
  final Map<String, bool> scannedItems;
  final List<Pickup> pickupData;
  final Map<String, Map<String, dynamic>> customerProgress;
  final bool allShipmentsScanned;
  final VoidCallback onSave;

  const PickupSaveButtonWidget({
    super.key,
    required this.scannedItems,
    required this.pickupData,
    required this.customerProgress,
    required this.allShipmentsScanned,
    required this.onSave,
  });

  /// แยกหมายเลขจัดส่งที่มีคอมม่า
  List<String> _splitShipmentNumbers(String shipmentNo) {
    if (shipmentNo.contains(',')) {
      return shipmentNo
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [shipmentNo];
  }

  @override
  Widget build(BuildContext context) {
    final totalScanned = scannedItems.values.where((scanned) => scanned).length;
    
    // Get all shipments from all pickups for counting
    final allAvailableShipments = <String>[];
    for (final pickup in pickupData) {
      final shipmentNumbers = _splitShipmentNumbers(pickup.shipmentNo);
      allAvailableShipments.addAll(shipmentNumbers);
    }
    final totalShipments = allAvailableShipments.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Save Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: allShipmentsScanned ? onSave : null,
            icon: Icon(
              allShipmentsScanned ? Icons.save : Icons.lock,
              size: 20,
            ),
            label: Text(
              allShipmentsScanned
                  ? 'บันทึกข้อมูลทั้งหมด (${customerProgress.length} ลูกค้า)'
                  : 'กรุณาสแกน Shipment',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: allShipmentsScanned
                  ? Colors.green.withOpacity(0.8)
                  : Colors.grey.withOpacity(0.3),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        
        // Progress info
        if (totalShipments > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'สแกนแล้ว: $totalScanned/$totalShipments รายการ',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}