import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/route.dart' as RouteModel;
import '../../services/route_service.dart';
import '../../models/member.dart';

class RouteManagementScreen extends StatefulWidget {
  final Member member;

  const RouteManagementScreen({super.key, required this.member});

  @override
  State<RouteManagementScreen> createState() => _RouteManagementScreenState();
}

class _RouteManagementScreenState extends State<RouteManagementScreen> {
  final RouteService _routeService = RouteService();
  final TextEditingController _searchController = TextEditingController();

  List<RouteModel.Route> _routes = [];
  List<RouteModel.Route> _filteredRoutes = [];
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;
  Map<String, dynamic>? _syncInfo;

  @override
  void initState() {
    super.initState();
    _loadRoutes();
    _loadSyncInfo();
    _searchController.addListener(_filterRoutes);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRoutes() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final routes = await _routeService.getRoutesFromFirestore();
      if (mounted) {
        setState(() {
          _routes = routes;
          _filteredRoutes = routes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'เกิดข้อผิดพลาดในการโหลดข้อมูล: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadSyncInfo() async {
    final syncInfo = await _routeService.getSyncInfo();
    if (mounted) {
      setState(() {
        _syncInfo = syncInfo;
      });
    }
  }

  Future<void> _syncRoutes() async {
    if (_isSyncing) return;

    setState(() {
      _isSyncing = true;
      _errorMessage = null;
    });

    try {
      final routes = await _routeService.syncRoutesFromAPI();
      if (mounted) {
        setState(() {
          _routes = routes;
          _filteredRoutes = routes;
          _isSyncing = false;
        });

        // อัปเดต sync info
        await _loadSyncInfo();

        // แสดง snackbar
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ซิงค์ข้อมูลสำเร็จ ${routes.length} เส้นทาง'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _errorMessage = 'เกิดข้อผิดพลาดในการซิงค์ข้อมูล: $e';
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterRoutes() {
    final searchTerm = _searchController.text.toLowerCase();
    setState(() {
      _filteredRoutes = _routes
          .where(
            (route) =>
                route.msCode.toLowerCase().contains(searchTerm) ||
                route.msName.toLowerCase().contains(searchTerm),
          )
          .toList();
    });
  }

  Future<void> _clearAllRoutes() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ยืนยันการลบ'),
        content: const Text('ต้องการลบข้อมูลเส้นทางทั้งหมดหรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('ลบ'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _routeService.clearAllRoutes();
        await _loadRoutes();
        await _loadSyncInfo();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ลบข้อมูลทั้งหมดสำเร็จ'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('เกิดข้อผิดพลาด: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('จัดการเส้นทาง'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _isSyncing ? null : _syncRoutes,
            icon: _isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync),
            tooltip: 'ซิงค์ข้อมูล',
          ),
          IconButton(
            onPressed: _routes.isNotEmpty ? _clearAllRoutes : null,
            icon: const Icon(Icons.delete_sweep),
            tooltip: 'ลบข้อมูลทั้งหมด',
          ),
        ],
      ),
      body: Column(
        children: [
          // Header Info
          if (_syncInfo != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.grey[100],
              child: Column(
                children: [
                  Text(
                    'ทั้งหมด ${_syncInfo!['total_routes']} เส้นทาง',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_syncInfo!['last_sync'] != null)
                    Text(
                      'ซิงค์ล่าสุด: ${_formatDateTime(_syncInfo!['last_sync'])}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                ],
              ),
            ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'ค้นหาด้วยรหัสหรือชื่อเส้นทาง...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),

          // Content
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('กำลังโหลดข้อมูล...'),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadRoutes,
              child: const Text('ลองใหม่'),
            ),
          ],
        ),
      );
    }

    if (_filteredRoutes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _routes.isEmpty ? Icons.route_outlined : Icons.search_off,
              size: 48,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              _routes.isEmpty
                  ? 'ยังไม่มีข้อมูลเส้นทาง'
                  : 'ไม่พบเส้นทางที่ค้นหา',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _routes.isEmpty
                  ? 'กดปุ่ม "ซิงค์" เพื่อดึงข้อมูลจาก API'
                  : 'ลองค้นหาด้วยคำอื่น',
              style: const TextStyle(color: Colors.grey),
            ),
            if (_routes.isEmpty) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _syncRoutes,
                icon: const Icon(Icons.sync),
                label: const Text('ซิงค์ข้อมูล'),
              ),
            ],
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _filteredRoutes.length,
      itemBuilder: (context, index) {
        final route = _filteredRoutes[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).primaryColor,
              child: const Icon(Icons.route, color: Colors.white, size: 20),
            ),
            title: Text(
              route.msName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('รหัส: ${route.msCode}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showRouteDetails(route),
          ),
        );
      },
    );
  }

  void _showRouteDetails(RouteModel.Route route) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(route.msName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('รหัสเส้นทาง', route.msCode),
            _buildDetailRow('ชื่อเส้นทาง', route.msName),
            if (route.createdAt != null)
              _buildDetailRow('สร้างเมื่อ', _formatDateTime(route.createdAt!)),
            if (route.updatedAt != null)
              _buildDetailRow(
                'อัปเดตล่าสุด',
                _formatDateTime(route.updatedAt!),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              '$label:',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(dynamic dateTime) {
    if (dateTime == null) return '';

    DateTime dt;
    if (dateTime is Timestamp) {
      dt = dateTime.toDate();
    } else if (dateTime is DateTime) {
      dt = dateTime;
    } else {
      return '';
    }

    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
