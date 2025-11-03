import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;
import '../../models/vehicle_schedule.dart';
import '../common/glass_widgets.dart';
import '../../screens/signature/full_screen_signature_screen.dart';

// Widget สำหรับแสดงสถานะตารางการเดินรถ
class VehicleScheduleStatusWidget extends StatelessWidget {
  final VehicleSchedule? startWork;
  final VehicleSchedule? endWork;
  final bool hasPendingStartWork; // ข้อมูลเริ่มงานที่รอบันทึก
  final bool hasPendingEndWork;   // ข้อมูลส่งงานที่รอบันทึก

  const VehicleScheduleStatusWidget({
    super.key, 
    this.startWork, 
    this.endWork,
    this.hasPendingStartWork = false,
    this.hasPendingEndWork = false,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'สถานะการทำงานล่าสุด',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          // เริ่มงาน
          _buildStatusItem(
            icon: Icons.play_circle_filled,
            title: 'เริ่มงาน',
            schedule: startWork,
            color: Colors.green,
            hasPendingData: hasPendingStartWork,
          ),

          const SizedBox(height: 12),

          // ส่งงาน
          _buildStatusItem(
            icon: Icons.stop_circle,
            title: 'ส่งงาน',
            schedule: endWork,
            color: Colors.blue,
            hasPendingData: hasPendingEndWork,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusItem({
    required IconData icon,
    required String title,
    required VehicleSchedule? schedule,
    required Color color,
    bool hasPendingData = false,
  }) {
    final bool isCompleted = schedule != null;
    final bool isPending = hasPendingData; // แก้ไข: แสดง pending ถ้ามี pending data เท่านั้น

    // Debug เฉพาะเมื่อมี pending data
    if (hasPendingData) {
      print('🟠 $title - PENDING STATUS DETECTED');
      print('  hasPendingData: $hasPendingData');
      print('  isCompleted: $isCompleted');
      print('  isPending: $isPending');
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isPending
            ? Colors.orange.withOpacity(0.1) // แสดงสีส้มถ้ามี pending data
            : isCompleted
                ? color.withOpacity(0.1)
                : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPending
              ? Colors.orange.withOpacity(0.3) // สีส้มถ้ามี pending data
              : isCompleted
                  ? color.withOpacity(0.3)
                  : Colors.white.withOpacity(0.2),
          width: isPending || isCompleted ? 2 : 1,
        ),
        boxShadow: isPending
            ? [
                BoxShadow(
                  color: Colors.orange.withOpacity(0.2),
                  blurRadius: 8,
                  spreadRadius: 0,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Icon(
                icon,
                color: isPending 
                    ? Colors.orange  // สีส้มถ้ามี pending data
                    : isCompleted 
                        ? color 
                        : Colors.white.withOpacity(0.5),
                size: 24,
              ),
              if (isPending) ...[
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.orange,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                    child: const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 8,
                    ),
                  ),
                ),
              ],
            ],
          ),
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
                if (isPending) ...[
                  // แสดงสถานะ pending ก่อน (มีความสำคัญกว่า)
                  const SizedBox(height: 4),
                  Text(
                    'รอบันทึกข้อมูล',
                    style: TextStyle(
                      color: Colors.orange.withOpacity(0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        color: Colors.orange.withOpacity(0.7),
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'พร้อมส่งข้อมูล',
                        style: TextStyle(
                          color: Colors.orange.withOpacity(0.7),
                          fontSize: 10,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ] else if (isCompleted) ...[
                  const SizedBox(height: 4),
                  Text(
                    'เวลา: ${_formatTime(schedule.timestamp)}',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'เลขไมล์: ${schedule.mileage} กม.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 12,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 4),
                  Text(
                    'ยังไม่ได้บันทึก',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 12,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isCompleted 
                  ? color 
                  : isPending 
                      ? Colors.orange 
                      : Colors.grey,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isPending) ...[
                  const Icon(
                    Icons.check_circle,
                    color: Colors.white,
                    size: 12,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  isCompleted 
                      ? 'เสร็จสิ้น' 
                      : isPending 
                          ? 'รอบันทึก'
                          : 'รอดำเนินการ',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}

// Widget สำหรับกรอกเลขไมล์
class ScheduleMileageInputWidget extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool isReadOnly;

  const ScheduleMileageInputWidget({
    super.key,
    required this.controller,
    required this.label,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isReadOnly) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: Colors.blue.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'ดูอย่างเดียว',
                    style: TextStyle(
                      color: Colors.blue,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            readOnly: isReadOnly,
            style: TextStyle(
              color: isReadOnly ? Colors.white.withOpacity(0.6) : Colors.white,
            ),
            decoration: InputDecoration(
              hintText: isReadOnly
                  ? 'ไม่สามารถแก้ไขได้'
                  : 'กรอกเลขไมล์ปัจจุบัน',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
              prefixIcon: Icon(
                Icons.speed,
                color: isReadOnly ? Colors.grey : Colors.orange,
              ),
              suffixText: 'กม.',
              suffixStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
              filled: true,
              fillColor: isReadOnly
                  ? Colors.white.withOpacity(0.05)
                  : Colors.white.withOpacity(0.1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isReadOnly
                      ? Colors.grey.withOpacity(0.3)
                      : Colors.white.withOpacity(0.3),
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isReadOnly ? Colors.grey : Colors.orange,
                  width: 2,
                ),
              ),
            ),
            validator: isReadOnly
                ? null
                : (value) {
                    if (value == null || value.isEmpty) {
                      return 'กรุณากรอกเลขไมล์';
                    }
                    final mileage = int.tryParse(value);
                    if (mileage == null || mileage <= 0) {
                      return 'กรุณากรอกเลขไมล์ที่ถูกต้อง';
                    }
                    return null;
                  },
          ),
        ],
      ),
    );
  }
}

// Widget สำหรับเลือกเส้นทาง
class RouteSelectionWidget extends StatefulWidget {
  final String? selectedRoute;
  final ValueChanged<String?> onChanged;

  const RouteSelectionWidget({
    super.key,
    required this.selectedRoute,
    required this.onChanged,
  });

  @override
  State<RouteSelectionWidget> createState() => _RouteSelectionWidgetState();
}

class _RouteSelectionWidgetState extends State<RouteSelectionWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  // รายการเส้นทางแบบ static
  static const List<String> _staticRoutes = [
    'สะเดา',
    'ภูเก็ต-พังงา-กระบี่',
    'สงขลา-ชุมพล',
    'ปัตตานี-สงขลา3',
    'ยะลา',
    'นรา-โกลก',
    'กระบี่-ตรัง',
    'ระโนด-นคร',
    'หาดใหญ่',
    'สตูล',
    'ตานี-ยะลา',
    'สุราษ',
    'พัทลุงVIP',
    'เยี่ยมลูกค้า',
    'ยะลา',
    'พัทลุง-นคร',
    'ยะลา-เบตง',
    'เกาะสมุย',
    'หาดใหญ2',
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onTapDown() {
    setState(() => _isPressed = true);
    _animationController.forward();
  }

  void _onTapUp() {
    setState(() => _isPressed = false);
    _animationController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'เส้นทางเดินรถ',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          AnimatedBuilder(
            animation: _scaleAnimation,
            builder: (context, child) => Transform.scale(
              scale: _scaleAnimation.value,
              child: GestureDetector(
                onTapDown: (_) => _onTapDown(),
                onTapUp: (_) => _onTapUp(),
                onTapCancel: () => _onTapUp(),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(_isPressed ? 0.15 : 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: widget.selectedRoute != null
                          ? Colors.orange.withOpacity(0.5)
                          : Colors.white.withOpacity(0.3),
                      width: widget.selectedRoute != null ? 2 : 1,
                    ),
                    boxShadow: widget.selectedRoute != null
                        ? [
                            BoxShadow(
                              color: Colors.orange.withOpacity(0.2),
                              blurRadius: 8,
                              spreadRadius: 0,
                            ),
                          ]
                        : null,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: widget.selectedRoute,
                      hint: Row(
                        children: [
                          Icon(Icons.route, color: Colors.orange),
                          const SizedBox(width: 12),
                          Text(
                            'เลือกเส้นทางเดินรถ',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.7),
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      onChanged: (newValue) {
                        // เพิ่ม haptic feedback
                        if (newValue != widget.selectedRoute) {
                          widget.onChanged(newValue);
                          // แสดงผลทันทีเมื่อมีการเปลี่ยนแปลง
                          setState(() {});
                        }
                      },
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      dropdownColor: const Color(0xFF1a252f),
                      icon: Icon(
                        Icons.arrow_drop_down,
                        color: Colors.white.withOpacity(0.7),
                      ),
                      isExpanded: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      items: _staticRoutes.map((route) {
                        final bool isSelected = widget.selectedRoute == route;
                        return DropdownMenuItem<String>(
                          value: route,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.check_circle : Icons.route,
                                  color: isSelected
                                      ? Colors.orange
                                      : Colors.white.withOpacity(0.7),
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    route,
                                    style: TextStyle(
                                      color: isSelected
                                          ? Colors.orange
                                          : Colors.white,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isSelected) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'เลือกแล้ว',
                                      style: TextStyle(
                                        color: Colors.orange,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Widget สำหรับปุ่มดำเนินการ
class VehicleScheduleButton extends StatelessWidget {
  final VehicleScheduleType type;
  final bool isEnabled;
  final bool isLoading;
  final VoidCallback? onPressed;

  const VehicleScheduleButton({
    super.key,
    required this.type,
    required this.isEnabled,
    this.isLoading = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: isEnabled && !isLoading ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled
              ? type.typeColor
              : Colors.grey.withOpacity(0.3),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: isEnabled ? 4 : 0,
        ),
        icon: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(type.typeIcon, style: const TextStyle(fontSize: 20)),
        label: Text(
          type.typeDisplayName,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// Widget สำหรับตัวเลือกพิเศษ
class AdditionalOptionsWidget extends StatelessWidget {
  final String? accommodationOption;
  final String? photoOption;
  final ValueChanged<String?> onAccommodationChanged;
  final ValueChanged<String?> onPhotoChanged;
  final bool isReadOnly;

  const AdditionalOptionsWidget({
    super.key,
    required this.accommodationOption,
    required this.photoOption,
    required this.onAccommodationChanged,
    required this.onPhotoChanged,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ตัวเลือกที่พัก
          Row(
            children: [
              Text(
                'บ้านเช่าวังเภสัช',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isReadOnly) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: Colors.blue.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'ดูอย่างเดียว',
                    style: TextStyle(
                      color: Colors.blue,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildOptionCard(
                  title: 'นอนบ้านเช่า',
                  icon: Icons.home,
                  isSelected: accommodationOption == 'นอนบ้านพัก',
                  onTap: isReadOnly
                      ? null
                      : () => onAccommodationChanged('นอนบ้านพัก'),
                  isReadOnly: isReadOnly,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildOptionCard(
                  title: 'ไม่นอนบ้านเช่า',
                  icon: Icons.home_outlined,
                  isSelected: accommodationOption == 'ไม่นอนบ้านพัก',
                  onTap: isReadOnly
                      ? null
                      : () => onAccommodationChanged('ไม่นอนบ้านพัก'),
                  isReadOnly: isReadOnly,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ตัวเลือกการถ่ายรูป
          Row(
            children: [
              Text(
                'การถ่ายรูป',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (isReadOnly) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: Colors.blue.withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'ดูอย่างเดียว',
                    style: TextStyle(
                      color: Colors.blue,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildOptionCard(
                  title: 'ถ่ายรูปส่ง',
                  icon: Icons.camera_alt,
                  isSelected: photoOption == 'ถ่ายรูปส่ง',
                  onTap: isReadOnly ? null : () => onPhotoChanged('ถ่ายรูปส่ง'),
                  isReadOnly: isReadOnly,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildOptionCard(
                  title: 'ไม่ถ่ายรูปส่ง',
                  icon: Icons.camera_alt_outlined,
                  isSelected: photoOption == 'ไม่ถ่ายรูปส่ง',
                  onTap: isReadOnly
                      ? null
                      : () => onPhotoChanged('ไม่ถ่ายรูปส่ง'),
                  isReadOnly: isReadOnly,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOptionCard({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback? onTap,
    bool isReadOnly = false,
  }) {
    return GestureDetector(
      onTap: isReadOnly ? null : onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? (isReadOnly
                    ? Colors.grey.withOpacity(0.2)
                    : Colors.orange.withOpacity(0.2))
              : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? (isReadOnly ? Colors.grey : Colors.orange)
                : Colors.white.withOpacity(0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected
                  ? (isReadOnly ? Colors.grey : Colors.orange)
                  : (isReadOnly
                        ? Colors.white.withOpacity(0.4)
                        : Colors.white.withOpacity(0.7)),
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected
                    ? (isReadOnly ? Colors.grey : Colors.orange)
                    : (isReadOnly
                          ? Colors.white.withOpacity(0.4)
                          : Colors.white.withOpacity(0.7)),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// Widget สำหรับปุ่มลายเซ็น
class SignaturePadWidget extends StatefulWidget {
  final Function(Uint8List?) onSignatureChanged;
  final bool shouldClear; // พารามิเตอร์สำหรับรีเซ็ตลายเซ็น

  const SignaturePadWidget({
    super.key, 
    required this.onSignatureChanged,
    this.shouldClear = false,
  });

  @override
  State<SignaturePadWidget> createState() => _SignaturePadWidgetState();
}

class _SignaturePadWidgetState extends State<SignaturePadWidget> {
  Uint8List? _signatureData;
  bool _lastClearState = false;

  @override
  void didUpdateWidget(SignaturePadWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // ตรวจสอบการเปลี่ยนแปลงของ shouldClear
    if (widget.shouldClear && !_lastClearState) {
      _clearSignature();
    }
    _lastClearState = widget.shouldClear;
  }

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ลายเซ็น',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_signatureData != null)
                TextButton(
                  onPressed: _clearSignature,
                  child: Text(
                    'ลบ',
                    style: TextStyle(
                      color: Colors.red.withOpacity(0.8),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          
          // ปุ่มสำหรับเปิดหน้าจอลายเซ็น
          GestureDetector(
            onTap: () => _openSignatureScreen(context),
            child: Container(
              width: double.infinity,
              height: 120,
              decoration: BoxDecoration(
                color: _signatureData != null 
                    ? Colors.green.withOpacity(0.1) 
                    : Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _signatureData != null 
                      ? Colors.green.withOpacity(0.5) 
                      : Colors.white.withOpacity(0.3),
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _signatureData != null 
                        ? Icons.check_circle 
                        : Icons.gesture,
                    size: 40,
                    color: _signatureData != null 
                        ? Colors.green 
                        : Colors.white.withOpacity(0.7),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _signatureData != null 
                        ? 'ลายเซ็นแล้ว - กดเพื่อเซ็นใหม่' 
                        : 'กดเพื่อเซ็นลายเซ็น',
                    style: TextStyle(
                      color: _signatureData != null 
                          ? Colors.green 
                          : Colors.white.withOpacity(0.7),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _clearSignature() {
    setState(() {
      _signatureData = null;
    });
    widget.onSignatureChanged(null);
  }

  Future<void> _openSignatureScreen(BuildContext context) async {
    try {
      print('Opening signature screen...');
      final dynamic result = await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => const FullScreenSignatureScreen(),
          fullscreenDialog: true,
        ),
      );

      print('Signature screen returned: ${result.runtimeType}');
      if (result is Uint8List) {
        print('Result is Uint8List with ${result.length} bytes');
      } else {
        print('Result is not Uint8List: $result');
      }

      if (mounted && result is Uint8List && result.isNotEmpty) {
        print('Setting signature data...');
        setState(() {
          _signatureData = result;
        });
        print('Calling onSignatureChanged...');
        widget.onSignatureChanged(result);
        print('Signature data set successfully');
      } else if (mounted && result == null) {
        // ผู้ใช้ยกเลิกการเซ็น
        print('User cancelled signature');
      } else {
        print('Invalid signature result: $result');
      }
    } catch (e) {
      print('Error opening signature screen: $e');
      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ไม่สามารถเปิดหน้าลายเซ็นได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}

// Widget สำหรับปุ่มบันทึกข้อมูล
class SaveDataButtonWidget extends StatelessWidget {
  final bool isEnabled;
  final bool isLoading;
  final VoidCallback? onPressed;

  const SaveDataButtonWidget({
    super.key,
    required this.isEnabled,
    this.isLoading = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    print('SaveDataButtonWidget build - isEnabled: $isEnabled, isLoading: $isLoading');
    
    return GlassContainer(
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton.icon(
          onPressed: isEnabled && !isLoading ? () {
            print('Save button pressed!');
            onPressed?.call();
          } : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: isEnabled
                ? Colors.blue.withOpacity(0.8)
                : Colors.grey.withOpacity(0.3),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: isEnabled ? 4 : 0,
          ),
          icon: isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save, size: 24),
          label: Text(
            isLoading ? 'กำลังบันทึก...' : 'บันทึกข้อมูล',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

// Simple Signature Dialog สำหรับป้องกัน LateInitializationError
class SimpleSignatureDialog extends StatefulWidget {
  final Function(Uint8List) onSignatureComplete;
  final VoidCallback onCancel;

  const SimpleSignatureDialog({
    super.key,
    required this.onSignatureComplete,
    required this.onCancel,
  });

  @override
  State<SimpleSignatureDialog> createState() => _SimpleSignatureDialogState();
}

class _SimpleSignatureDialogState extends State<SimpleSignatureDialog> {
  final List<Offset?> _points = <Offset?>[];
  final GlobalKey _signatureKey = GlobalKey();
  bool _isCapturing = false;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.orange.withOpacity(0.5), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.2),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  topRight: Radius.circular(14),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.edit, color: Colors.orange, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'เซ็นลายเซ็น',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: widget.onCancel,
                    icon: Icon(Icons.close, color: Colors.white, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(),
                  ),
                ],
              ),
            ),
            
            // Signature Area
            Flexible(
              child: Container(
                margin: const EdgeInsets.all(12),
                height: 180,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                child: RepaintBoundary(
                  key: _signatureKey,
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: GestureDetector(
                      onPanStart: (details) {
                        setState(() {
                          _points.add(details.localPosition);
                        });
                      },
                      onPanUpdate: (details) {
                        setState(() {
                          _points.add(details.localPosition);
                        });
                      },
                      onPanEnd: (details) {
                        setState(() {
                          _points.add(null);
                        });
                      },
                      child: CustomPaint(
                        painter: _SimpleSignaturePainter(_points),
                        size: Size.infinite,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            
            // Instruction
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'ใช้นิ้วเซ็นลายเซ็นในกรอบสีขาว',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            
            // Buttons
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _clearSignature,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.withOpacity(0.8),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.clear, size: 14),
                          const SizedBox(width: 4),
                          Text('ล้าง', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _points.isEmpty || _isCapturing ? null : _saveSignature,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _points.isEmpty ? Colors.grey.withOpacity(0.3) : Colors.green.withOpacity(0.8),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isCapturing
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check, size: 14),
                                const SizedBox(width: 4),
                                Text('บันทึก', style: TextStyle(fontSize: 12)),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _clearSignature() {
    setState(() {
      _points.clear();
    });
  }

  Future<void> _saveSignature() async {
    if (_isCapturing || _points.isEmpty) return;

    setState(() {
      _isCapturing = true;
    });

    try {
      await Future.delayed(const Duration(milliseconds: 50));

      final RenderRepaintBoundary? boundary =
          _signatureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;

      if (boundary == null) {
        print('Cannot find RenderRepaintBoundary');
        return;
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        final Uint8List imageBytes = byteData.buffer.asUint8List();
        print('Simple signature captured: ${imageBytes.length} bytes');
        widget.onSignatureComplete(imageBytes);
      } else {
        print('Failed to capture signature - byteData is null');
      }
    } catch (e) {
      print('Error capturing simple signature: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }
}

class _SimpleSignaturePainter extends CustomPainter {
  final List<Offset?> points;

  _SimpleSignaturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = Colors.black
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
