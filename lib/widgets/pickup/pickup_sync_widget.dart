import 'package:flutter/material.dart';
import '../../models/route.dart' as RouteModel;
import '../common/glass_widgets.dart';

class PickupSyncWidget extends StatelessWidget {
  final List<RouteModel.Route> routes;
  final bool isLoading;
  final Function(String) onSyncRoute;
  final VoidCallback onSyncAllRoutes;

  const PickupSyncWidget({
    super.key,
    required this.routes,
    required this.isLoading,
    required this.onSyncRoute,
    required this.onSyncAllRoutes,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sync All Routes
          GlassContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.sync,
                      color: Colors.blue[300],
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Sync All Routes',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'ซิงค์ข้อมูล Pickup จาก API ของทุกเส้นทางพร้อมกัน',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: GlassButton(
                    text: isLoading ? 'กำลังซิงค์...' : 'Sync ทุกเส้นทาง (${routes.length} routes)',
                    onPressed: isLoading ? null : onSyncAllRoutes,
                    icon: isLoading ? Icons.hourglass_empty : Icons.cloud_sync,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Individual Route Sync
          GlassContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.route,
                      color: Colors.orange[300],
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Sync Individual Routes',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'เลือกเส้นทางที่ต้องการซิงค์ข้อมูล Pickup แยกแต่ละเส้นทาง',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                
                // Routes List
                if (routes.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.warning_amber,
                            size: 48,
                            color: Colors.orange.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'ไม่พบข้อมูลเส้นทาง',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'โปรดตรวจสอบว่ามีข้อมูลเส้นทางใน Firestore',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.6),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: routes.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final route = routes[index];
                      return _buildRouteCard(route);
                    },
                  ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // API Information
          GlassContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.green[300],
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'API Information',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildInfoRow('Base URL', 'https://www.wangpharma.com/API/1061/pickup.php'),
                _buildInfoRow('Method', 'GET'),
                _buildInfoRow('Parameter', 'route={route_code}'),
                _buildInfoRow('Example', 'https://www.wangpharma.com/API/1061/pickup.php?route=L1-1'),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Incremental Update',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[300],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ระบบใช้ mem_code เป็น identifier และตรวจสอบการเปลี่ยนแปลงจาก lg_set + lg_box',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteCard(RouteModel.Route route) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route.msCode,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  route.msName.isNotEmpty ? route.msName : 'ไม่มีชื่อเส้นทาง',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          GlassButton(
            text: isLoading ? 'Syncing...' : 'Sync',
            onPressed: isLoading ? null : () => onSyncRoute(route.msCode),
            icon: isLoading ? Icons.hourglass_empty : Icons.cloud_download,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}