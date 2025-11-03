import 'package:flutter/material.dart';
import '../../services/cloud_functions_service.dart';

class SyncRoutesWidget extends StatefulWidget {
  final VoidCallback? onSyncCompleted;

  const SyncRoutesWidget({
    super.key,
    this.onSyncCompleted,
  });

  @override
  State<SyncRoutesWidget> createState() => _SyncRoutesWidgetState();
}

class _SyncRoutesWidgetState extends State<SyncRoutesWidget> {
  bool _isLoading = false;
  String _statusMessage = '';
  Map<String, dynamic>? _syncData;

  @override
  void initState() {
    super.initState();
    _loadSyncStatus();
  }

  Future<void> _loadSyncStatus() async {
    try {
      final result = await CloudFunctionsService.getRouteSyncStatus();
      
      if (result['success'] == true && mounted) {
        setState(() {
          _syncData = result['data'];
          _statusMessage = _syncData!['total_routes'] > 0
              ? '✅ Routes loaded: ${_syncData!['total_routes']} routes available'
              : '⚠️ No routes found. Please sync routes first.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = '❌ Error loading route status: $e';
        });
      }
    }
  }

  Future<void> _syncRoutes() async {
    setState(() {
      _isLoading = true;
      _statusMessage = 'Syncing routes from API...';
    });

    try {
      final result = await CloudFunctionsService.syncRouteData();
      
      if (result['success'] == true) {
        final data = result['data']['data'];
        setState(() {
          _statusMessage = '✅ Routes synced successfully!\n'
              'Total routes: ${data['total_routes']}\n'
              'Sync time: ${data['sync_timestamp']}';
          _syncData = data;
        });
        
        // Call callback to refresh other parts of the UI
        widget.onSyncCompleted?.call();
      } else {
        setState(() {
          _statusMessage = '❌ Route sync failed: ${result['error']}';
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = '❌ Exception during route sync: $e';
      });
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🛣️ Route Management',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Current Status
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                border: Border.all(color: Colors.blue[200]!),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Current Status:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.blue[800],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _statusMessage.isEmpty ? 'Loading...' : _statusMessage,
                    style: TextStyle(color: Colors.blue[700]),
                  ),
                  if (_syncData != null && _syncData!['last_sync'] != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Last sync: ${_syncData!['last_sync'].toString()}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _syncRoutes,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync),
                    label: Text(_isLoading ? 'Syncing...' : 'Sync Routes'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _loadSyncStatus,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Route Details
            if (_syncData != null && _syncData!['total_routes'] > 0) ...[
              Text(
                'Available Routes:',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  border: Border.all(color: Colors.green[200]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '✅ Total Routes: ${_syncData!['total_routes']}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green[800],
                      ),
                    ),
                    if (_syncData!['api_response_count'] != null)
                      Text(
                        'API Response Count: ${_syncData!['api_response_count']}',
                        style: TextStyle(color: Colors.green[700]),
                      ),
                    if (_syncData!['sync_by'] != null)
                      Text(
                        'Synced by: ${_syncData!['sync_by']}',
                        style: TextStyle(color: Colors.green[700]),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Important Notice
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                border: Border.all(color: Colors.orange[200]!),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info, color: Colors.orange[800]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Routes must be synced before pickup data can be synchronized. '
                      'This ensures that all valid routes are available for pickup assignments.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.orange[800],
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
}