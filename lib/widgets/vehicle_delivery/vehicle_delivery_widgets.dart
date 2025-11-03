import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/vehicle_delivery.dart';
import '../../models/vehicle.dart';
import '../common/glass_widgets.dart';

// Widget แสดงสถานะการรับ-ส่งรถ
class VehicleDeliveryStatusWidget extends StatelessWidget {
  final VehicleDelivery? pickup;
  final VehicleDelivery? returnVehicle;

  const VehicleDeliveryStatusWidget({
    super.key,
    this.pickup,
    this.returnVehicle,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'สถานะวันนี้',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          // สถานะรับรถ
          _buildStatusRow(
            icon: Icons.directions_car,
            title: 'เริ่มงาน',
            delivery: pickup,
            color: Colors.green,
          ),

          const SizedBox(height: 12),

          // สถานะส่งรถ
          _buildStatusRow(
            icon: Icons.keyboard_return,
            title: 'ส่งงาน',
            delivery: returnVehicle,
            color: Colors.blue,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow({
    required IconData icon,
    required String title,
    required VehicleDelivery? delivery,
    required Color color,
  }) {
    final bool isCompleted = delivery != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isCompleted
            ? color.withOpacity(0.2)
            : Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isCompleted
              ? color.withOpacity(0.5)
              : Colors.grey.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: isCompleted ? color : Colors.grey, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                if (isCompleted) ...[
                  Text(
                    'เวลา: ${delivery.formattedTime}',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    'เลขไมค์: ${delivery.vehicleMileage.toStringAsFixed(0)} กม.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                ] else ...[
                  Text(
                    'ยังไม่ได้ดำเนินการ',
                    style: TextStyle(
                      color: Colors.grey.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            isCompleted ? Icons.check_circle : Icons.radio_button_unchecked,
            color: isCompleted ? color : Colors.grey,
            size: 20,
          ),
        ],
      ),
    );
  }
}

// Widget ปุ่มสำหรับรับ-ส่งรถ
class VehicleDeliveryButton extends StatelessWidget {
  final VehicleDeliveryType type;
  final bool isEnabled;
  final bool isLoading;
  final VoidCallback? onPressed;

  const VehicleDeliveryButton({
    super.key,
    required this.type,
    required this.isEnabled,
    required this.isLoading,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = type == VehicleDeliveryType.pickup
        ? Colors.green
        : Colors.blue;

    final IconData icon = type == VehicleDeliveryType.pickup
        ? Icons.directions_car
        : Icons.keyboard_return;

    final String title = type == VehicleDeliveryType.pickup ? 'เริ่มงาน' : 'ส่งงาน';

    return Container(
      width: double.infinity,
      height: 60,
      child: ElevatedButton.icon(
        onPressed: isEnabled && !isLoading ? onPressed : null,
        icon: isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Icon(icon, size: 24),
        label: Text(
          isLoading ? 'กำลังดำเนินการ...' : title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled
              ? color.withOpacity(0.8)
              : Colors.grey.withOpacity(0.5),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: isEnabled ? 4 : 0,
        ),
      ),
    );
  }
}

// Widget สำหรับเลือกรถ
class VehicleSelectionWidget extends StatelessWidget {
  final List<Vehicle> vehicles;
  final Vehicle? selectedVehicle;
  final ValueChanged<Vehicle?> onVehicleSelected;

  const VehicleSelectionWidget({
    super.key,
    required this.vehicles,
    this.selectedVehicle,
    required this.onVehicleSelected,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'เลือกรถ',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          if (vehicles.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.orange.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_outlined, color: Colors.orange, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'ไม่พบรถร่วมวังเภสัชที่สามารถใช้งานได้',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            DropdownButtonFormField<Vehicle>(
              value: selectedVehicle,
              decoration: InputDecoration(
                hintText: 'เลือกรถที่ต้องการ',
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
                filled: true,
                fillColor: Colors.white.withOpacity(0.1),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.orange, width: 2),
                ),
              ),
              dropdownColor: Colors.grey[800],
              icon: Icon(
                Icons.keyboard_arrow_down,
                color: Colors.white.withOpacity(0.7),
              ),
              style: const TextStyle(color: Colors.white),
              items: vehicles.map((vehicle) {
                return DropdownMenuItem<Vehicle>(
                  value: vehicle,
                  child: Text(
                    '${vehicle.licensePlate} (${vehicle.vehicleType})',
                    style: const TextStyle(color: Colors.white),
                  ),
                );
              }).toList(),
              onChanged: onVehicleSelected,
              validator: (value) {
                if (value == null) {
                  return 'กรุณาเลือกรถ';
                }
                return null;
              },
            ),
          ],
        ],
      ),
    );
  }
}

// Widget สำหรับกรอกเลขไมค์
class MileageInputWidget extends StatelessWidget {
  final TextEditingController controller;
  final String label;

  const MileageInputWidget({
    super.key,
    required this.controller,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              hintText: 'กรอกเลขไมล์รถ (กิโลเมตร)',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
              suffixText: 'กม.',
              suffixStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.white.withOpacity(0.3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.orange, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.red, width: 2),
              ),
            ),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'กรุณากรอกเลขไมค์รถ';
              }
              final int? mileage = int.tryParse(value);
              if (mileage == null || mileage < 0) {
                return 'กรุณากรอกตัวเลขที่ถูกต้อง';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }
}

// Widget แสดงรูปภาพที่เลือก
class ImagePreviewWidget extends StatelessWidget {
  final File? image;
  final VoidCallback? onTakePhoto;
  final VoidCallback? onRemovePhoto;

  const ImagePreviewWidget({
    super.key,
    this.image,
    this.onTakePhoto,
    this.onRemovePhoto,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'รูปภาพประกอบ',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          if (image != null) ...[
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.orange.withOpacity(0.5),
                  width: 2,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(image!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onTakePhoto,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('ถ่ายใหม่'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.withOpacity(0.8),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onRemovePhoto,
                    icon: const Icon(Icons.delete),
                    label: const Text('ลบรูป'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.withOpacity(0.8),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Container(
              width: double.infinity,
              height: 200,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.grey.withOpacity(0.3),
                  width: 2,
                  style: BorderStyle.solid,
                ),
              ),
              child: InkWell(
                onTap: onTakePhoto,
                borderRadius: BorderRadius.circular(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.camera_alt_outlined,
                      size: 48,
                      color: Colors.white.withOpacity(0.6),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'แตะเพื่อถ่ายรูป',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Widget แสดงประวัติการรับ-ส่งรถ
class DeliveryHistoryWidget extends StatelessWidget {
  final List<VehicleDelivery> deliveries;
  final bool isLoading;

  const DeliveryHistoryWidget({
    super.key,
    required this.deliveries,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ประวัติล่าสุด',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          if (isLoading) ...[
            const Center(
              child: CircularProgressIndicator(color: Colors.orange),
            ),
          ] else if (deliveries.isEmpty) ...[
            Center(
              child: Column(
                children: [
                  Icon(
                    Icons.history,
                    size: 48,
                    color: Colors.white.withOpacity(0.5),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'ยังไม่มีประวัติการรับ-ส่งรถ',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            ...deliveries
                .take(5)
                .map((delivery) => _buildHistoryItem(delivery)),
          ],
        ],
      ),
    );
  }

  Widget _buildHistoryItem(VehicleDelivery delivery) {
    final Color color = delivery.type == VehicleDeliveryType.pickup
        ? Colors.green
        : Colors.blue;

    final IconData icon = delivery.type == VehicleDeliveryType.pickup
        ? Icons.directions_car
        : Icons.keyboard_return;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${delivery.typeDisplayName} - ${delivery.vehicleLicensePlate}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${delivery.formattedDate} ${delivery.formattedTime} | ${delivery.vehicleMileage} กม.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 12,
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
