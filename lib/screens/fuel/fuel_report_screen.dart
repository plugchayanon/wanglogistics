import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/member.dart';
import '../../models/vehicle.dart';
import '../../widgets/common/app_drawer.dart';
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../../services/vehicle_service.dart';
import 'fuel_detail_screen.dart';
import '../../utils/design_system.dart';

class FuelReportScreen extends StatefulWidget {
  final Member member;

  const FuelReportScreen({super.key, required this.member});

  @override
  State<FuelReportScreen> createState() => _FuelReportScreenState();
}

class _FuelReportScreenState extends State<FuelReportScreen> {
  List<Map<String, dynamic>> _vehicles = [];
  bool _isLoadingVehicles = false;
  bool _isLoadingData = false;
  final VehicleService _vehicleService = VehicleService();
  String? _selectedVehicleId;
  DateTime _selectedMonth = DateTime.now();
  Set<String> _datesWithData = {};

  @override
  void initState() {
    super.initState();
    // โหลดข้อมูลหลังจากหน้าโหลดเสร็จ
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadVehicles();
    });
  }

  Future<void> _loadVehicles() async {
    try {
      setState(() {
        _isLoadingVehicles = true;
      });

      print('Loading vehicles with fuel data...');
      
      // ดึงรถทั้งหมดแล้วเช็คแบบ parallel เพื่อเพิ่มความเร็ว
      final vehicleList = await _vehicleService.getAllVehicles();
      print('Found ${vehicleList.length} vehicles in Vehicle collection');
      
      // สร้าง Future ทั้งหมดและรันพร้อมกัน (parallel execution)
      final futures = vehicleList.map((vehicle) async {
        final fuelRecords = await FirebaseFirestore.instance
            .collection('Logistics')
            .doc('Fuel Consumption')
            .collection(vehicle.licenseNumber)
            .limit(1)
            .get();
        
        if (fuelRecords.docs.isNotEmpty) {
          return {
            'vehicleId': vehicle.licenseNumber,
            'vehicle': vehicle,
          };
        }
        return null;
      }).toList();
      
      // รอให้ทุก query เสร็จพร้อมกัน (ลดเวลาจากการ query ทีละคัน)
      final results = await Future.wait(futures);
      
      // กรองเอาเฉพาะที่ไม่เป็น null
      final vehicles = results.where((v) => v != null).cast<Map<String, dynamic>>().toList();

      print('Final vehicles with fuel data found: ${vehicles.length}');
      setState(() {
        _vehicles = vehicles;
        _isLoadingVehicles = false;
        // Auto-select รถคันแรกและโหลดข้อมูล
        if (vehicles.isNotEmpty && _selectedVehicleId == null) {
          _selectedVehicleId = vehicles[0]['vehicleId'];
          _loadFuelDataForMonth();
        }
      });
    } catch (e) {
      print('Error loading vehicles: $e');
      setState(() {
        _isLoadingVehicles = false;
      });
    }
  }

  Future<void> _loadFuelDataForMonth() async {
    if (_selectedVehicleId == null) return;

    try {
      setState(() {
        _isLoadingData = true;
      });

      Set<String> dates = {};
      
      // คำนวณช่วงวันที่ของเดือนที่เลือก
      final startOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
      final endOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
      
      final startDateKey = '${startOfMonth.year}-${startOfMonth.month.toString().padLeft(2, '0')}-01';
      final endDateKey = '${endOfMonth.year}-${endOfMonth.month.toString().padLeft(2, '0')}-${endOfMonth.day.toString().padLeft(2, '0')}';
      
      print('Loading fuel data for $_selectedVehicleId from $startDateKey to $endDateKey');
      
      // ดึงข้อมูลเฉพาะเดือนที่เลือก
      final vehicleCollection = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('Fuel Consumption')
          .collection(_selectedVehicleId!)
          .where(FieldPath.documentId, isGreaterThanOrEqualTo: startDateKey)
          .where(FieldPath.documentId, isLessThanOrEqualTo: endDateKey + '\uf8ff')
          .get();

      print('Found ${vehicleCollection.docs.length} documents for this month');

      for (final doc in vehicleCollection.docs) {
        final docId = doc.id; // document ID format: YYYY-MM-DD_unique หรือ Date+unique
        
        // แยกวันที่จาก document ID (เอาส่วนก่อน underscore หรือ plus)
        String dateKey;
        if (docId.contains('_')) {
          dateKey = docId.split('_')[0]; // กรณี YYYY-MM-DD_unique
        } else if (docId.contains('+')) {
          dateKey = docId.split('+')[0]; // กรณี YYYY-MM-DD+unique
        } else {
          dateKey = docId; // กรณีเป็นวันที่ล้วนๆ
        }
        
        // ตรวจสอบว่า dateKey เป็นรูปแบบวันที่ที่ถูกต้อง (YYYY-MM-DD)
        if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateKey)) {
          dates.add(dateKey);
        }
      }

      print('Found ${dates.length} unique dates with data');

      setState(() {
        _datesWithData = dates;
        _isLoadingData = false;
      });
    } catch (e) {
      print('Error loading fuel data: $e');
      setState(() {
        _isLoadingData = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BackgroundGradient(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text(
              'รายงานการใช้เชื้อเพลิง',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
            elevation: 0,
          ),
          drawer: AppDrawer(member: widget.member),
          body: Stack(
            children: [
              _buildBody(),
              // Loading overlay เฉพาะตอนโหลดข้อมูล
              if (_isLoadingData)
                Container(
                  color: Colors.black.withOpacity(0.3),
                  child: const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    // แสดง loading เฉพาะตอนโหลดรถ
    if (_isLoadingVehicles) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
        ),
      );
    }

    if (_vehicles.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.local_gas_station,
              size: DesignSystem.responsiveIconSize(context, 64, minSize: 48, maxSize: 96),
              color: Colors.grey,
            ),
            context.heightBox(16),
            Text(
              'กดปุ่มรีเฟรชเพื่อโหลดรายการรถ',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                  ),
            ),
            context.heightBox(8),
            Text(
              'กดที่ปุ่มรีเฟรชด้านบนขวา',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withOpacity(0.7),
                  ),
            ),
            context.heightBox(24),
            ElevatedButton.icon(
              onPressed: _loadVehicles,
              icon: const Icon(Icons.refresh),
              label: const Text('โหลดรายการรถ'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: DesignSystem.responsiveSymmetric(
                  context,
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _buildCalendarView();
  }

  Widget _buildCalendarView() {
    return SingleChildScrollView(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, all: 16.0),
        child: Column(
          children: [
            _buildVehicleDropdown(),
            context.heightBox(16),
            _buildMonthNavigation(),
            context.heightBox(16),
            _buildCalendarGrid(),
            context.heightBox(16),
            _buildLegend(),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleDropdown() {
    return GlassContainer(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, all: 6.0),
        child: Row(
          children: [ 
            Icon(
              Icons.local_shipping,
              color: Colors.orange,
              size: DesignSystem.responsiveIconSize(context, 24, minSize: 20, maxSize: 32),
            ),
            context.widthBox(12),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedVehicleId,
                  hint: Text(
                    'เลือกทะเบียนรถ',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.white.withOpacity(0.6),
                        ),
                  ),
                  isExpanded: true,
                  dropdownColor: Colors.grey[900],
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white,
                      ),
                  items: _vehicles.map((vehicleData) {
                    final vehicleId = vehicleData['vehicleId'] as String;
                    final vehicle = vehicleData['vehicle'] as Vehicle?;
                    final displayName = vehicle?.licenseNumber ?? vehicleId;
                    final vehicleType = vehicle?.vehicleType ?? '';
                    
                    return DropdownMenuItem<String>(
                      value: vehicleId,
                      child: Text(
                        vehicleType.isNotEmpty 
                            ? '$displayName ($vehicleType)'
                            : displayName,
                      ),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _selectedVehicleId = newValue;
                      });
                      _loadFuelDataForMonth();
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthNavigation() {
    final thaiMonths = [
      'มกราคม', 'กุมภาพันธ์', 'มีนาคม', 'เมษายน', 'พฤษภาคม', 'มิถุนายน',
      'กรกฎาคม', 'สิงหาคม', 'กันยายน', 'ตุลาคม', 'พฤศจิกายน', 'ธันวาคม'
    ];
    
    return GlassContainer(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, horizontal: 16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () {
                setState(() {
                  _selectedMonth = DateTime(
                    _selectedMonth.year,
                    _selectedMonth.month - 1,
                  );
                });
                _loadFuelDataForMonth();
              },
              icon: const Icon(Icons.chevron_left, color: Colors.white),
            ),
            Text(
              '${thaiMonths[_selectedMonth.month - 1]} ${_selectedMonth.year + 543}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            IconButton(
              onPressed: () {
                setState(() {
                  _selectedMonth = DateTime(
                    _selectedMonth.year,
                    _selectedMonth.month + 1,
                  );
                });
                _loadFuelDataForMonth();
              },
              icon: const Icon(Icons.chevron_right, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarGrid() {
    final daysInMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      0,
    ).day;
    
    final firstDayOfMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month,
      1,
    );
    
    final weekdayOfFirstDay = firstDayOfMonth.weekday;
    final startOffset = weekdayOfFirstDay % 7; // Convert to 0=Sunday format
    
    final weekDays = ['อา', 'จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส'];
    
    // Calculate the number of rows needed
    final totalCells = startOffset + daysInMonth;
    final numRows = (totalCells / 7).ceil();
    
    // Get responsive spacing
    final cellSpacing = DesignSystem.responsiveSpacing(context, 4, minSpacing: 2, maxSpacing: 8);
    
    return GlassContainer(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, all: 12.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with weekday names
            Row(
              children: weekDays.map((day) => Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Colors.white.withOpacity(0.7),
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              )).toList(),
            ),
            context.heightBox(8),
            const Divider(color: Colors.white24),
            context.heightBox(8),
            // Calendar days
            AspectRatio(
              aspectRatio: 7 / numRows,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1.0,
                  crossAxisSpacing: cellSpacing,
                  mainAxisSpacing: cellSpacing,
                ),
                itemCount: startOffset + daysInMonth,
                itemBuilder: (context, index) {
                  if (index < startOffset) {
                    return const SizedBox.shrink();
                  }
                  
                  final day = index - startOffset + 1;
                  final dateKey = '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
                  final hasData = _datesWithData.contains(dateKey);
                  
                  return _buildDayCell(day, hasData, dateKey);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayCell(int day, bool hasData, String dateKey) {
    final isToday = DateTime.now().year == _selectedMonth.year &&
        DateTime.now().month == _selectedMonth.month &&
        DateTime.now().day == day;
    
    return GestureDetector(
      onTap: hasData ? () {
        // Navigate to detail for this date
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FuelDetailScreen(
              vehicleId: _selectedVehicleId!,
              member: widget.member,
            ),
          ),
        );
      } : null,
      child: Container(
        decoration: BoxDecoration(
          color: hasData 
              ? Colors.green.withOpacity(0.3)
              : Colors.red.withOpacity(0.3),
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
          ),
          border: Border.all(
            color: isToday 
                ? Colors.orange
                : (hasData ? Colors.green : Colors.red).withOpacity(0.5),
            width: isToday ? 2 : 1,
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  day.toString(),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                      ),
                ),
                if (hasData)
                  Icon(
                    Icons.check_circle,
                    size: DesignSystem.responsiveIconSize(context, 12, minSize: 10, maxSize: 16),
                    color: Colors.green,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegend() {
    return GlassContainer(
      child: Padding(
        padding: DesignSystem.responsivePadding(context, all: 16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildLegendItem(
              color: Colors.green,
              label: 'มีข้อมูล',
              icon: Icons.check_circle,
            ),
            _buildLegendItem(
              color: Colors.red,
              label: 'ไม่มีข้อมูล',
              icon: Icons.cancel,
            ),
            _buildLegendItem(
              color: Colors.orange,
              label: 'วันนี้',
              icon: Icons.today,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem({
    required Color color,
    required String label,
    required IconData icon,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          color: color,
          size: DesignSystem.responsiveIconSize(context, 16, minSize: 14, maxSize: 20),
        ),
        context.widthBox(4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white.withOpacity(0.8),
              ),
        ),
      ],
    );
  }
}
