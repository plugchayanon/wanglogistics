import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/member.dart';
import '../../models/vehicle.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../services/vehicle_service.dart';
import 'package:url_launcher/url_launcher.dart';

class FuelDetailScreen extends StatefulWidget {
  final String vehicleId;
  final Member member;

  const FuelDetailScreen({
    super.key,
    required this.vehicleId,
    required this.member,
  });

  @override
  State<FuelDetailScreen> createState() => _FuelDetailScreenState();
}

class _FuelDetailScreenState extends State<FuelDetailScreen> {
  List<Map<String, dynamic>> _dateRecords = [];
  bool _isLoading = true;
  Vehicle? _vehicle;
  final VehicleService _vehicleService = VehicleService();
  String? _selectedDate;
  Map<String, dynamic>? _selectedRecordData;

  @override
  void initState() {
    super.initState();
    _loadVehicleData();
    _loadDateRecords();
  }

  Future<void> _loadVehicleData() async {
    try {
      final vehicle = await _vehicleService.getVehicleByLicense(widget.vehicleId);
      setState(() {
        _vehicle = vehicle;
      });
    } catch (e) {
      print('Error loading vehicle data: $e');
    }
  }

  Future<void> _loadDateRecords() async {
    try {
      setState(() {
        _isLoading = true;
      });

      List<Map<String, dynamic>> dateRecords = [];

      // ดึงข้อมูลจาก Logistics/Fuel Consumption/ทะเบียนรถ/
      final vehicleCollection = await FirebaseFirestore.instance
          .collection('Logistics')
          .doc('Fuel Consumption')
          .collection(widget.vehicleId)
          .get();

      for (final doc in vehicleCollection.docs) {
        final dateKey = doc.id; // วันที่เป็น document ID
        final data = doc.data();
        
        dateRecords.add({
          'dateKey': dateKey,
          'data': data,
          'documentId': doc.id,
        });
      }

      // เรียงตามวันที่
      dateRecords.sort((a, b) => b['dateKey'].compareTo(a['dateKey']));

      setState(() {
        _dateRecords = dateRecords;
        _isLoading = false;
        // Auto-select วันที่แรก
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
      // แยกวันที่จาก document ID (เอาส่วนก่อน underscore หรือ plus)
      String cleanDate = dateKey;
      if (dateKey.contains('_')) {
        cleanDate = dateKey.split('_')[0];
      } else if (dateKey.contains('+')) {
        cleanDate = dateKey.split('+')[0];
      }
      
      // ถ้า dateKey เป็นรูปแบบ YYYY-MM-DD
      final parts = cleanDate.split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
      // ถ้าเป็นรูปแบบอื่น ให้แสดงตามเดิม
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
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'ย้อนกลับ',
            ),
            title: Text(
              'รายละเอียดรถ ${_vehicle?.licenseNumber ?? widget.vehicleId}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            centerTitle: true,
            elevation: 0,
            actions: [
              IconButton(
                onPressed: _loadDateRecords,
                icon: const Icon(Icons.refresh),
                tooltip: 'รีเฟรช',
              ),
            ],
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
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.calendar_today,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'ไม่พบข้อมูลการเติมเชื้อเพลิง',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 18,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'ยังไม่มีการบันทึกข้อมูลสำหรับรถคันนี้',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 14,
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
            _buildDateDropdown(),
            const SizedBox(height: 16),
            if (_selectedRecordData != null) ...[
              _buildInfoCards(),
              const SizedBox(height: 16),
              _buildImageSection(),
              const SizedBox(height: 16),
              _buildStaticMapSection(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCards() {
    if (_selectedRecordData == null) return const SizedBox.shrink();

    final employeeId = _selectedRecordData?['userId']?.toString() ?? '-';
    final mileage = _selectedRecordData?['mileageReading']?.toString() ?? '-';
    final amount = _selectedRecordData?['totalCost']?.toString() ?? '-';
    final liters = _selectedRecordData?['fuelAmount']?.toString() ?? '-';
    final price = _selectedRecordData?['fuelPrice']?.toString() ?? '-';

    return GlassContainer(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildInfoRow('รหัสพนักงาน', employeeId, Icons.badge),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('เลขไมล์', mileage, Icons.speed),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('จำนวนเงิน', '$amount บาท', Icons.payments),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('จำนวนลิตร', '$liters ลิตร', Icons.local_gas_station),
            const Divider(color: Colors.white24, height: 24),
            _buildInfoRow('ราคาน้ำมัน', '$price บาท/ลิตร', Icons.attach_money),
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
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildDateDropdown() {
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
      // หาวันที่แรกและวันที่สุดท้ายจาก dateRecords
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

      // หา current selected date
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
          // ให้เลือกได้เฉพาะวันที่มีข้อมูล
          return dates.any((d) => 
            d.year == date.year && 
            d.month == date.month && 
            d.day == date.day
          );
        },
      );

      if (picked != null && mounted) {
        // หา dateKey ที่ตรงกับวันที่เลือก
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
          int.parse(parts[0]), // year
          int.parse(parts[1]), // month
          int.parse(parts[2]), // day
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

  Widget _buildImageSection() {
    final imageUrls = <String>[];
    
    // ดึงรูปภาพตามฟิลด์ที่บันทึกจริงใน Firestore
    final mileageImageUrl = _selectedRecordData?['mileageImageUrl'] as String?;
    final pumpNumberImageUrl = _selectedRecordData?['pumpNumberImageUrl'] as String?;
    final receiptImageUrl = _selectedRecordData?['receiptImageUrl'] as String?;
    final carImageUrl = _selectedRecordData?['carImageUrl'] as String?;
    
    if (mileageImageUrl != null && mileageImageUrl.isNotEmpty) {
      imageUrls.add(mileageImageUrl);
    }
    if (pumpNumberImageUrl != null && pumpNumberImageUrl.isNotEmpty) {
      imageUrls.add(pumpNumberImageUrl);
    }
    if (receiptImageUrl != null && receiptImageUrl.isNotEmpty) {
      imageUrls.add(receiptImageUrl);
    }
    if (carImageUrl != null && carImageUrl.isNotEmpty) {
      imageUrls.add(carImageUrl);
    }
    
    if (imageUrls.isEmpty) {
      return const SizedBox.shrink();
    }

    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Row(
              children: [
                Icon(Icons.image, color: Colors.orange, size: 20),
                SizedBox(width: 8),
                Text(
                  'รูปภาพ',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 200,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: imageUrls.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      imageUrls[index],
                      width: 200,
                      height: 200,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: 200,
                          height: 200,
                          color: Colors.grey[800],
                          child: const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                SizedBox(height: 8),
                                Text(
                                  'ไม่สามารถโหลดรูปภาพได้',
                                  style: TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildStaticMapSection() {
    final latitude = _selectedRecordData?['latitude'];
    final longitude = _selectedRecordData?['longitude'];
    
    // แปลงเป็น double
    double? lat;
    double? lng;
    
    if (latitude != null) {
      if (latitude is double) {
        lat = latitude;
      } else if (latitude is int) {
        lat = latitude.toDouble();
      } else if (latitude is String) {
        lat = double.tryParse(latitude);
      }
    }
    
    if (longitude != null) {
      if (longitude is double) {
        lng = longitude;
      } else if (longitude is int) {
        lng = longitude.toDouble();
      } else if (longitude is String) {
        lng = double.tryParse(longitude);
      }
    }
    
    if (lat == null || lng == null) {
      return const SizedBox.shrink();
    }

    // Google Static Maps API
    const apiKey = 'AIzaSyDielh4GcYaeCIbL-Sh24S1jhFvHdhlORY'; // ต้องใส่ API Key
    final staticMapUrl = 'https://maps.googleapis.com/maps/api/staticmap?'
        'center=$lat,$lng'
        '&zoom=15'
        '&size=600x300'
        '&markers=color:red%7C$lat,$lng'
        '&key=$apiKey';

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
          // แสดงพิกัด
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.my_location, color: Colors.orange, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Lat: ${lat.toStringAsFixed(6)}, Long: ${lng.toStringAsFixed(6)}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Google Static Map
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: apiKey == 'YOUR_GOOGLE_MAPS_API_KEY'
                  ? Container(
                      height: 300,
                      color: Colors.grey[800],
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.map, size: 48, color: Colors.grey),
                            SizedBox(height: 8),
                            Text(
                              'ต้องการ Google Maps API Key',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Image.network(
                      staticMapUrl,
                      width: double.infinity,
                      height: 300,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 300,
                          color: Colors.grey[800],
                          child: const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.map, size: 48, color: Colors.grey),
                                SizedBox(height: 8),
                                Text(
                                  'ไม่สามารถโหลดแผนที่ได้',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          // ปุ่มเปิด Google Maps
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ElevatedButton.icon(
              onPressed: () => _openMap(lat!, lng!),
              icon: const Icon(Icons.open_in_new),
              label: const Text('เปิดใน Google Maps'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 45),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openMap(double latitude, double longitude) async {
    final url = 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    final uri = Uri.parse(url);
    
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch $url';
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ไม่สามารถเปิดแผนที่ได้')),
        );
      }
    }
  }
}
