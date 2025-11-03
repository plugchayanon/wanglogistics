import 'package:flutter/material.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../services/pickup_service.dart';
import '../../models/pickup.dart';
import '../../models/route.dart' as RouteModel;
import '../../widgets/pickup/pickup_list_widget.dart';
import '../../widgets/pickup/pickup_sync_widget.dart';

class PickupManagementScreen extends StatefulWidget {
  const PickupManagementScreen({super.key});

  @override
  State<PickupManagementScreen> createState() => _PickupManagementScreenState();
}

class _PickupManagementScreenState extends State<PickupManagementScreen> with TickerProviderStateMixin {
  final PickupService _pickupService = PickupService();
  late TabController _tabController;
  
  List<RouteModel.Route> _routes = [];
  List<Pickup> _pickups = [];
  RouteModel.Route? _selectedRoute;
  bool _isLoading = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadInitialData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final routes = await _pickupService.getAvailableRoutes();
      setState(() {
        _routes = routes;
        if (routes.isNotEmpty) {
          _selectedRoute = routes.first;
          _loadPickupsForRoute(_selectedRoute!.msCode);
        }
      });
    } catch (e) {
      _showErrorSnackbar('Error loading routes: $e');
    }
    setState(() => _isLoading = false);
  }

  Future<void> _loadPickupsForRoute(String routeCode) async {
    setState(() => _isLoading = true);
    try {
      final pickups = await _pickupService.getPickupsByRoute(routeCode);
      setState(() => _pickups = pickups);
    } catch (e) {
      _showErrorSnackbar('Error loading pickups: $e');
    }
    setState(() => _isLoading = false);
  }

  Future<void> _syncRoute(String routeCode) async {
    setState(() => _isLoading = true);
    try {
      final result = await _pickupService.syncPickupData(routeCode);
      
      if (result['success']) {
        final stats = result['statistics'];
        _showSuccessSnackbar(
          'Sync completed!\nAdded: ${stats['added']}, Updated: ${stats['updated']}, Unchanged: ${stats['unchanged']}'
        );
        // Refresh the pickup list
        await _loadPickupsForRoute(routeCode);
      } else {
        _showErrorSnackbar('Sync failed: ${result['message']}');
      }
    } catch (e) {
      _showErrorSnackbar('Error during sync: $e');
    }
    setState(() => _isLoading = false);
  }

  Future<void> _syncAllRoutes() async {
    setState(() => _isLoading = true);
    try {
      final result = await _pickupService.syncAllRoutes();
      
      if (result['success']) {
        final summary = result['summary'];
        _showSuccessSnackbar(
          'Batch sync completed!\nSuccessful: ${summary['successful']}, Failed: ${summary['failed']}'
        );
        // Refresh current route
        if (_selectedRoute != null) {
          await _loadPickupsForRoute(_selectedRoute!.msCode);
        }
      } else {
        _showErrorSnackbar('Batch sync failed: ${result['message']}');
      }
    } catch (e) {
      _showErrorSnackbar('Error during batch sync: $e');
    }
    setState(() => _isLoading = false);
  }

  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showErrorSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BackgroundGradient(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Pickup Management'),
          centerTitle: true,
          bottom: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(icon: Icon(Icons.local_shipping), text: 'Pickup List'),
              Tab(icon: Icon(Icons.sync), text: 'Sync Data'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            // Pickup List Tab
            _buildPickupListTab(),
            
            // Sync Data Tab
            _buildSyncDataTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildPickupListTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Route Selection
          GlassContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select Route',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<RouteModel.Route>(
                  value: _selectedRoute,
                  items: _routes.map((route) {
                    return DropdownMenuItem(
                      value: route,
                      child: Text('${route.msCode} - ${route.msName}'),
                    );
                  }).toList(),
                  onChanged: (route) {
                    if (route != null) {
                      setState(() => _selectedRoute = route);
                      _loadPickupsForRoute(route.msCode);
                    }
                  },
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Search Bar
          GlassContainer(
            child: TextField(
              onChanged: (query) => setState(() => _searchQuery = query),
              decoration: const InputDecoration(
                hintText: 'Search by customer code or name...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Pickup List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : PickupListWidget(
                    pickups: _pickups,
                    searchQuery: _searchQuery,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncDataTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: PickupSyncWidget(
              routes: _routes,
              isLoading: _isLoading,
              onSyncRoute: _syncRoute,
              onSyncAllRoutes: _syncAllRoutes,
            ),
          ),
        ],
      ),
    );
  }
}