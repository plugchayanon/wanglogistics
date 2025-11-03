import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/member.dart';
import '../../widgets/common/app_drawer.dart';
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../../utils/design_system.dart';
import 'vehicle_schedule_detail_screen.dart';

class VehicleScheduleReportScreen extends StatefulWidget {
  final Member member;

  const VehicleScheduleReportScreen({super.key, required this.member});

  @override
  State<VehicleScheduleReportScreen> createState() => _VehicleScheduleReportScreenState();
}

class _VehicleScheduleReportScreenState extends State<VehicleScheduleReportScreen> {
  bool _isLoadingData = false;
  bool _isLoadingEmployees = false;
  DateTime _selectedMonth = DateTime.now();
  Set<String> _datesWithData = {};
  String? _selectedEmployeeId;
  // userIds ที่มี subcollection จริงใน Logistics/schedule/{userid}
  List<String> _scheduleUserIds = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadEmployees();
    });
  }

  Future<void> _loadEmployees() async {
    try {
      setState(() {
        _isLoadingEmployees = true;
      });

      print('Loading employees with schedule data...');
      
      // ดึงรายการพนักงานทั้งหมดจาก Logistics/members/member collection
      final membersSnapshot = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('members')
          .collection('member')
          .where('role', isEqualTo: 'user')
          .get();
      
      print('Found ${membersSnapshot.docs.length} users (role=user) in database');
      
      // เช็คแบบ parallel ว่าพนักงานคนไหนมีข้อมูล schedule บ้าง
      final futures = membersSnapshot.docs.map((memberDoc) async {
        final userId = memberDoc.id;
        try {
          final scheduleRecords = await FirebaseFirestore.instance
              .collection('Logistics')
              .doc('schedule')
              .collection(userId)
              .limit(1)
              .get()
              .timeout(Duration(seconds: 3));
          
          if (scheduleRecords.docs.isNotEmpty) {
            print('✓ User $userId has schedule data');
            return userId;
          }
        } catch (e) {
          print('✗ User $userId: $e');
        }
        return null;
      }).toList();
      
      // รอให้ทุก query เสร็จพร้อมกัน
      final results = await Future.wait(futures);
      
      // กรองเอาเฉพาะที่ไม่เป็น null
      final userIdsWithSchedule = results.where((id) => id != null).cast<String>().toList();

      print('Final employees with schedule data: ${userIdsWithSchedule.length}');

      if (mounted) {
        setState(() {
          _scheduleUserIds = userIdsWithSchedule;
          _isLoadingEmployees = false;
          // Auto-select พนักงานคนแรกและโหลดข้อมูล
          if (userIdsWithSchedule.isNotEmpty && _selectedEmployeeId == null) {
            _selectedEmployeeId = userIdsWithSchedule[0];
            _loadScheduleDataForMonth();
          }
        });
      }
    } catch (e) {
      print('Error loading employees: $e');
      if (mounted) {
        setState(() {
          _scheduleUserIds = [widget.member.id];
          _selectedEmployeeId = widget.member.id;
          _isLoadingEmployees = false;
        });
      }
    }
  }

  Future<void> _loadScheduleDataForMonth() async {
    if (_selectedEmployeeId == null) return;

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
      
      print('Loading schedule data for $_selectedEmployeeId from $startDateKey to $endDateKey');
      
      // ดึงข้อมูลเฉพาะเดือนที่เลือก
      final scheduleCollection = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('schedule')
          .collection(_selectedEmployeeId!)
          .where(FieldPath.documentId, isGreaterThanOrEqualTo: startDateKey)
          .where(FieldPath.documentId, isLessThanOrEqualTo: endDateKey + '\uf8ff')
          .get();

      print('Found ${scheduleCollection.docs.length} documents for this month');

      for (final doc in scheduleCollection.docs) {
        final docId = doc.id; // document ID format: YYYY-MM-DD_timestamp หรือ Date+unique
        
        // แยกวันที่จาก document ID (เอาส่วนก่อน underscore หรือ plus)
        String dateKey;
        if (docId.contains('_')) {
          dateKey = docId.split('_')[0]; // กรณี YYYY-MM-DD_timestamp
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
      print('Error loading schedule data: $e');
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
              'รายงานตารางการเข้างาน',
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
              if (_isLoadingData || _isLoadingEmployees)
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
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildEmployeeDropdown(),
            SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
            _buildMonthNavigation(),
            SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
            _buildCalendarGrid(),
            SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
            _buildLegend(),
          ],
        ),
      ),
    );
  }

  Widget _buildEmployeeDropdown() {
    return GlassContainer(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          children: [
            Icon(
              Icons.people,
              color: Colors.orange,
              size: DesignSystem.responsiveIconSize(context, 24),
            ),
            SizedBox(width: DesignSystem.responsiveSpacing(context, 12)),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedEmployeeId,
                  hint: Text(
                    'เลือกพนักงาน',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: DesignSystem.responsiveFontSize(context, 16),
                    ),
                  ),
                  isExpanded: true,
                  dropdownColor: Colors.grey[900],
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: DesignSystem.responsiveFontSize(context, 16),
                  ),
                  items: _scheduleUserIds.map((id) {
                    return DropdownMenuItem<String>(
                      value: id,
                      child: Text(id),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null && newValue != _selectedEmployeeId) {
                      setState(() {
                        _selectedEmployeeId = newValue;
                      });
                      _loadScheduleDataForMonth();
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
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(
                Icons.chevron_left,
                color: Colors.white,
                size: DesignSystem.responsiveIconSize(context, 32),
              ),
              onPressed: () {
                setState(() {
                  _selectedMonth = DateTime(
                    _selectedMonth.year,
                    _selectedMonth.month - 1,
                  );
                });
                _loadScheduleDataForMonth();
              },
            ),
            Text(
              '${thaiMonths[_selectedMonth.month - 1]} ${_selectedMonth.year + 543}',
              style: TextStyle(
                color: Colors.white,
                fontSize: DesignSystem.responsiveFontSize(context, 18),
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.chevron_right,
                color: Colors.white,
                size: DesignSystem.responsiveIconSize(context, 32),
              ),
              onPressed: () {
                setState(() {
                  _selectedMonth = DateTime(
                    _selectedMonth.year,
                    _selectedMonth.month + 1,
                  );
                });
                _loadScheduleDataForMonth();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarGrid() {
    final firstDayOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
    final lastDayOfMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0);
    final daysInMonth = lastDayOfMonth.day;
    final startWeekday = firstDayOfMonth.weekday % 7;

    final List<Widget> dayWidgets = [];

    // หัวตาราง (วัน)
    final dayHeaders = ['อา', 'จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส'];
    for (final day in dayHeaders) {
      dayWidgets.add(
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              day,
              style: TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: DesignSystem.responsiveFontSize(context, 14),
              ),
            ),
          ),
        ),
      );
    }

    // ช่องว่างก่อนวันที่ 1
    for (int i = 0; i < startWeekday; i++) {
      dayWidgets.add(const SizedBox.shrink());
    }

    // วันที่ในเดือน
    for (int day = 1; day <= daysInMonth; day++) {
      final dateKey = '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
      final hasData = _datesWithData.contains(dateKey);
      dayWidgets.add(_buildDayCell(day, hasData, dateKey));
    }

    final numRows = ((startWeekday + daysInMonth) / 7).ceil() + 1;

    return GlassContainer(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: AspectRatio(
          aspectRatio: 7 / numRows,
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: dayWidgets,
          ),
        ),
      ),
    );
  }

  Widget _buildDayCell(int day, bool hasData, String dateKey) {
    return GestureDetector(
      onTap: hasData ? () {
        // Navigate to detail screen for this date
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VehicleScheduleDetailScreen(
              vehicleId: _selectedEmployeeId!,
              selectedDate: dateKey,
              member: widget.member,
            ),
          ),
        );
      } : null,
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: hasData ? Colors.green.withOpacity(0.3) : Colors.red.withOpacity(0.3),
          borderRadius: BorderRadius.circular(DesignSystem.responsiveRadius(context, 8)),
          border: Border.all(
            color: hasData ? Colors.green : Colors.red.withOpacity(0.5),
            width: 1,
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  day.toString(),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: DesignSystem.responsiveFontSize(context, 16),
                  ),
                ),
                if (hasData)
                  Icon(
                    Icons.check_circle,
                    color: Colors.green,
                    size: DesignSystem.responsiveIconSize(context, 12),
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
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildLegendItem(Colors.green, 'มีข้อมูล'),
            _buildLegendItem(Colors.red, 'ไม่มีข้อมูล'),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color.withOpacity(0.3),
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
        Text(
          label,
          style: TextStyle(
            color: Colors.white,
            fontSize: DesignSystem.responsiveFontSize(context, 14),
          ),
        ),
      ],
    );
  }
}
