import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/member.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../utils/design_system.dart';

class VehicleScheduleDetailScreen extends StatefulWidget {
  final Member member;
  final String vehicleId;
  final String selectedDate;

  const VehicleScheduleDetailScreen({
    super.key,
    required this.member,
    required this.vehicleId,
    required this.selectedDate,
  });

  @override
  State<VehicleScheduleDetailScreen> createState() => _VehicleScheduleDetailScreenState();
}

class _VehicleScheduleDetailScreenState extends State<VehicleScheduleDetailScreen> {
  List<Map<String, dynamic>> _dateRecords = [];
  String? _selectedDate;
  Map<String, dynamic>? _selectedRecordData;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadDateRecords();
  }

  Future<void> _loadDateRecords() async {
    try {
      setState(() {
        _isLoading = true;
      });

      List<Map<String, dynamic>> dateRecords = [];

      final vehicleCollection = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('Vehicle Schedule')
          .collection(widget.vehicleId)
          .get();

      for (final doc in vehicleCollection.docs) {
        final dateKey = doc.id;
        final data = doc.data();
        
        dateRecords.add({
          'dateKey': dateKey,
          'data': data,
          'documentId': doc.id,
        });
      }

      dateRecords.sort((a, b) => b['dateKey'].compareTo(a['dateKey']));

      setState(() {
        _dateRecords = dateRecords;
        _isLoading = false;
        if (dateRecords.isNotEmpty && _selectedDate == null) {
          _selectedDate = dateRecords[0]['dateKey'];
          _selectedRecordData = dateRecords[0]['data'];
        }
      });
    } catch (e) {
      print('Error loading date records: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _formatDateKey(String dateKey) {
    try {
      String cleanDate = dateKey;
      if (dateKey.contains('_')) {
        cleanDate = dateKey.split('_')[0];
      } else if (dateKey.contains('+')) {
        cleanDate = dateKey.split('+')[0];
      }
      
      final parts = cleanDate.split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
      return dateKey;
    } catch (e) {
      return dateKey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BackgroundGradient(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(
              'รายละเอียดตารางเดินรถ - ${widget.vehicleId}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.orange),
        ),
      );
    }

    if (_dateRecords.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: DesignSystem.responsiveIconSize(context, 64),
              color: Colors.white54,
            ),
            SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
            Text(
              'ไม่พบข้อมูลตารางเดินรถ',
              style: TextStyle(
                color: Colors.white,
                fontSize: DesignSystem.responsiveFontSize(context, 18),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDateSelector(),
            const SizedBox(height: 16),
            if (_selectedRecordData != null) ...[
              _buildInfoCards(),
              const SizedBox(height: 16),
              _buildStaticMapSection(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDateSelector() {
    return GlassContainer(
      child: InkWell(
        onTap: _showDatePickerDialog,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_today,
                color: Colors.orange,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _selectedDate != null 
                    ? _formatDateKey(_selectedDate!) 
                    : 'เลือกวันที่',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_drop_down,
                color: Colors.white70,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDatePickerDialog() async {
    if (_dateRecords.isEmpty) return;

    try {
      final dates = <DateTime>[];
      for (final record in _dateRecords) {
        final dateKey = record['dateKey'] as String;
        final date = _parseDateKey(dateKey);
        if (date != null) {
          dates.add(date);
        }
      }

      if (dates.isEmpty) return;

      dates.sort();
      final firstDate = dates.first;
      final lastDate = dates.last;

      DateTime? currentDate;
      if (_selectedDate != null) {
        currentDate = _parseDateKey(_selectedDate!);
      }
      currentDate ??= lastDate;

      final DateTime? picked = await showDatePicker(
        context: context,
        initialDate: currentDate,
        firstDate: firstDate,
        lastDate: lastDate,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.dark(
                primary: Colors.orange,
                onPrimary: Colors.white,
                surface: Color(0xFF2C2C2C),
                onSurface: Colors.white,
              ),
              dialogBackgroundColor: const Color(0xFF1E1E1E),
            ),
            child: child!,
          );
        },
        selectableDayPredicate: (DateTime date) {
          return dates.any((d) => 
            d.year == date.year && 
            d.month == date.month && 
            d.day == date.day
          );
        },
      );

      if (picked != null && mounted) {
        final selectedDateKey = _findDateKeyForDate(picked);
        if (selectedDateKey != null) {
          final selectedRecord = _dateRecords.firstWhere(
            (record) => record['dateKey'] == selectedDateKey,
          );
          setState(() {
            _selectedDate = selectedDateKey;
            _selectedRecordData = selectedRecord['data'];
          });
        }
      }
    } catch (e) {
      print('Error showing date picker: $e');
    }
  }

  DateTime? _parseDateKey(String dateKey) {
    try {
      String cleanDate = dateKey;
      if (dateKey.contains('_')) {
        cleanDate = dateKey.split('_')[0];
      } else if (dateKey.contains('+')) {
        cleanDate = dateKey.split('+')[0];
      }
      
      final parts = cleanDate.split('-');
      if (parts.length == 3) {
        return DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }
    } catch (e) {
      print('Error parsing date key: $e');
    }
    return null;
  }

  String? _findDateKeyForDate(DateTime date) {
    for (final record in _dateRecords) {
      final dateKey = record['dateKey'] as String;
      final recordDate = _parseDateKey(dateKey);
      if (recordDate != null &&
          recordDate.year == date.year &&
          recordDate.month == date.month &&
          recordDate.day == date.day) {
        return dateKey;
      }
    }
    return null;
  }

  Widget _buildInfoCards() {
    if (_selectedRecordData == null) return const SizedBox.shrink();

    final memberId = _selectedRecordData?['memberId']?.toString() ?? '-';
    final routeId = _selectedRecordData?['routeId']?.toString() ?? '-';
    final mileage = _selectedRecordData?['mileage']?.toString() ?? '-';
    final type = _selectedRecordData?['type']?.toString() ?? '-';
    final notes = _selectedRecordData?['notes']?.toString() ?? '-';

    // แปลง type เป็นภาษาไทย
    String typeDisplay = type;
    if (type.contains('startWork')) {
      typeDisplay = '🚀 เริ่มงาน';
    } else if (type.contains('endWork')) {
      typeDisplay = '🏁 ส่งงาน';
    }

    return GlassContainer(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildInfoRow('รหัสพนักงาน', memberId, Icons.badge),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('เส้นทาง', routeId, Icons.route),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('เลขไมล์', mileage, Icons.speed),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('ประเภท', typeDisplay, Icons.access_time),
            if (notes != '-') ...[
              const Divider(color: Colors.white24, height: 24),
              _buildInfoRow('หมายเหตุ', notes, Icons.note),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.orange, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStaticMapSection() {
    final latitude = _selectedRecordData?['latitude'];
    final longitude = _selectedRecordData?['longitude'];

    if (latitude == null || longitude == null) {
      return const SizedBox.shrink();
    }

    final lat = latitude.toString();
    final lng = longitude.toString();

    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Row(
              children: [
                Icon(Icons.map, color: Colors.orange, size: 20),
                SizedBox(width: 8),
                Text(
                  'แผนที่',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildStaticMap(lat, lng),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on, color: Colors.orange, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'GPS: $lat, $lng',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openMap(lat, lng),
                    icon: const Icon(Icons.map),
                    label: const Text('เปิดใน Google Maps'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaticMap(String lat, String lng) {
    const apiKey = 'AIzaSyDielh4GcYaeCIbL-Sh24S1jhFvHdhlORY'; // TODO: เพิ่ม API Key

    final staticMapUrl = 'https://maps.googleapis.com/maps/api/staticmap?'
        'center=$lat,$lng&zoom=15&size=600x300&markers=color:red%7C$lat,$lng&key=$apiKey';

    return Image.network(
      staticMapUrl,
      height: 300,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 300,
          color: Colors.grey[800],
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.broken_image, size: 48, color: Colors.grey),
                SizedBox(height: 8),
                Text(
                  'ไม่สามารถโหลดแผนที่ได้',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openMap(String lat, String lng) async {
    final url = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }
}
