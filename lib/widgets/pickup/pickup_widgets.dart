import 'package:flutter/material.dart';
import '../../models/pickup.dart';

/// Widget สำหรับแสดงข้อมูล Pickup Item
class PickupItemWidget extends StatelessWidget {
  final String shipmentNo;
  final Pickup pickup;
  final bool isScanned;
  final String? customerProgress;

  const PickupItemWidget({
    super.key,
    required this.shipmentNo,
    required this.pickup,
    required this.isScanned,
    this.customerProgress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isScanned
            ? Colors.green.withOpacity(0.1)
            : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isScanned
              ? Colors.green.withOpacity(0.3)
              : Colors.white.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // Status Icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isScanned
                  ? Colors.green.withOpacity(0.2)
                  : Colors.orange.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              isScanned ? Icons.check_circle : Icons.qr_code,
              color: isScanned ? Colors.green : Colors.orange,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),

          // Shipment Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        shipmentNo,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    // Show progress badge if applicable
                    if (customerProgress != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.5),
                          ),
                        ),
                        child: Text(
                          customerProgress!,
                          style: TextStyle(
                            color: Colors.orange[300],
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${pickup.memName} (${pickup.memCode})',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget สำหรับแสดงสถานะการเสร็จสิ้น
class PickupCompletionWidget extends StatelessWidget {
  const PickupCompletionWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 80,
            color: Colors.green.withOpacity(0.7),
          ),
          const SizedBox(height: 16),
          Text(
            'เสร็จสิ้นแล้ว!',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Colors.white.withOpacity(0.8),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'ทุกรายการได้ทำการขึ้นของเรียบร้อยแล้ว',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Colors.white.withOpacity(0.6),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Widget สำหรับแสดงข้อมูลเส้นทางและรถ
class PickupHeaderWidget extends StatelessWidget {
  final String? selectedRoute;
  final String? selectedVehicle;

  const PickupHeaderWidget({
    super.key,
    this.selectedRoute,
    this.selectedVehicle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.local_shipping, size: 48, color: Colors.white),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ระบบขึ้นของ',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                selectedRoute ?? 'ไม่พบข้อมูลเส้นทาง',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.white.withOpacity(0.8),
                ),
              ),
              if (selectedVehicle != null)
                Text(
                  'ทะเบียน: $selectedVehicle',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withOpacity(0.6),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Widget สำหรับ QR Scanner Input
class QRScannerInputWidget extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onCameraPressed;
  final Function(String) onSubmitted;

  const QRScannerInputWidget({
    super.key,
    required this.controller,
    required this.onCameraPressed,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.qr_code_scanner,
              color: Colors.white.withOpacity(0.8),
              size: 24,
            ),
            const SizedBox(width: 8),
            Text(
              'สแกน QR Code',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: (value) {
                  // Trigger rebuild for suffix icon
                },
                onSubmitted: (value) {
                  if (value.isNotEmpty) {
                    onSubmitted(value);
                    controller.clear();
                  }
                },
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'สแกนหรือพิมพ์ QR Code ที่นี่',
                  hintStyle: TextStyle(
                    color: Colors.white.withOpacity(0.6),
                  ),
                  prefixIcon: Icon(
                    Icons.qr_code,
                    color: Colors.white.withOpacity(0.7),
                  ),
                  suffixIcon: controller.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            Icons.send,
                            color: Colors.orange.withOpacity(0.8),
                          ),
                          onPressed: () {
                            if (controller.text.isNotEmpty) {
                              onSubmitted(controller.text);
                              controller.clear();
                            }
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.orange.withOpacity(0.5),
                ),
              ),
              child: IconButton(
                onPressed: onCameraPressed,
                icon: Icon(
                  Icons.camera_alt,
                  color: Colors.orange[300],
                  size: 20,
                ),
                tooltip: 'เปิดกล้องสแกน QR',
              ),
            ),
          ],
        ),
      ],
    );
  }
}