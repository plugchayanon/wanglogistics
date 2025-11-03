import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/pickup.dart';
import '../common/glass_widgets.dart';

class PickupListWidget extends StatelessWidget {
  final List<Pickup> pickups;
  final String searchQuery;

  const PickupListWidget({
    super.key,
    required this.pickups,
    required this.searchQuery,
  });

  List<Pickup> get filteredPickups {
    if (searchQuery.isEmpty) return pickups;
    
    return pickups.where((pickup) {
      final query = searchQuery.toLowerCase();
      return pickup.memCode.toLowerCase().contains(query) ||
             pickup.memName.toLowerCase().contains(query) ||
             pickup.memOwner.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = filteredPickups;
    
    if (filtered.isEmpty) {
      return GlassContainer(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: 64,
                color: Colors.white.withValues(alpha: 0.7),
              ),
              const SizedBox(height: 16),
              Text(
                searchQuery.isEmpty 
                  ? 'No pickup data found'
                  : 'No results found for "$searchQuery"',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final pickup = filtered[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildPickupCard(context, pickup),
        );
      },
    );
  }

  Widget _buildPickupCard(BuildContext context, Pickup pickup) {
    return GlassContainer(
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: Colors.blue.withValues(alpha: 0.3),
          child: Text(
            pickup.memNo,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        title: Text(
          pickup.memName,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'รหัสลูกค้า: ${pickup.memCode}',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
            ),
            Text(
              'เส้นทาง: ${pickup.memRoute}',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Status indicator
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: pickup.invoice == 0 
                  ? Colors.orange.withValues(alpha: 0.3)
                  : Colors.green.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: pickup.invoice == 0 
                    ? Colors.orange
                    : Colors.green,
                ),
              ),
              child: Text(
                pickup.invoice == 0 ? 'ลังสินค้า' : 'ใบวางบิล',
                style: TextStyle(
                  color: pickup.invoice == 0 ? Colors.orange : Colors.green,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.expand_more, color: Colors.white),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoSection('ข้อมูลร้าน', [
                  _buildInfoRow('ที่อยู่', pickup.memAddress),
                  _buildInfoRow('เบอร์โทร', pickup.memPhoneshop),
                  _buildInfoRow('วันเปิด-ปิด', '${pickup.memDaystart} - ${pickup.memDayend}'),
                  _buildInfoRow('เวลาเปิด', pickup.memTime),
                ]),
                
                const SizedBox(height: 16),
                
                _buildInfoSection('ข้อมูลการส่ง', [
                  _buildInfoRow('จำนวนชุด', pickup.lgSet),
                  _buildInfoRow('จำนวนลัง', pickup.lgBox),
                  _buildInfoRow('วันกำหนดส่ง', pickup.lgStdate),
                  _buildInfoRow('เวลาออกรถ', pickup.lgSttime),
                ]),
                
                const SizedBox(height: 16),
                
                _buildInfoSection('ข้อมูลพนักงาน', [
                  _buildInfoRow('ฝ่ายขาย', pickup.memSale),
                  _buildInfoRow('QC', pickup.memQc),
                  _buildInfoRow('Pack', pickup.memPack),
                  _buildInfoRow('Logistic', pickup.memLogistic),
                ]),
                
                const SizedBox(height: 16),
                
                _buildInfoSection('ผู้ติดต่อ', [
                  _buildContactRow('เจ้าของร้าน', pickup.memOwner, pickup.memOwnermobile),
                  _buildContactRow('เภสัชกร', pickup.memPharma, pickup.memPharmamobile),
                ]),
                
                const SizedBox(height: 16),
                
                _buildInfoSection('ข้อมูลการส่งล่าสุด', [
                  _buildInfoRow('วันที่ส่ง', pickup.lastDship),
                  _buildInfoRow('เวลาส่ง', pickup.lastTship),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '-',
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

  Widget _buildContactRow(String label, String name, String phone) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.isNotEmpty ? name : '-',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                if (phone.isNotEmpty)
                  GestureDetector(
                    onTap: () => _makePhoneCall(phone),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.phone, size: 16, color: Colors.green),
                          const SizedBox(width: 4),
                          Text(
                            phone,
                            style: const TextStyle(
                              color: Colors.green,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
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

  Future<void> _makePhoneCall(String phoneNumber) async {
    final uri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }
}