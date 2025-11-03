import 'package:flutter/material.dart';
import '../../models/shipping_item.dart';
import '../common/glass_widgets.dart';

class ShippingItemCard extends StatelessWidget {
  final ShippingItem item;
  final VoidCallback onTap;

  const ShippingItemCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Debug: แสดงข้อมูลรูปภาพ
    print('🖼️ ShippingItemCard - memCode: ${item.memCode}, memImg: "${item.memImg}"');
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: GlassContainer(
        padding: const EdgeInsets.all(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Row(
            children: [
              // Store Image
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.white.withOpacity(0.1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: item.memImg.isNotEmpty
                      ? Image.network(
                          item.memImg,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value: loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                    : null,
                                strokeWidth: 2,
                                color: Colors.blue,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            print('Image load error for ${item.memCode}: $error');
                            print('Image URL: ${item.memImg}');
                            return Icon(
                              Icons.store,
                              color: Colors.white.withOpacity(0.6),
                              size: 30,
                            );
                          },
                        )
                      : Icon(
                          Icons.store,
                          color: Colors.white.withOpacity(0.6),
                          size: 30,
                        ),
                ),
              ),
              
              const SizedBox(width: 16),
              
              // Store Information
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Store Name
                    Text(
                      item.memName.isNotEmpty ? item.memName : 'ไม่ระบุชื่อร้าน',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    
                    const SizedBox(height: 4),
                    
                    // Store Code
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        item.memCode,
                        style: const TextStyle(
                          color: Colors.blue,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 8),
                    
                    // Address
                    Text(
                      'พนักงาน: ID ${item.userId}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                      ),
                    ),
                    
                    const SizedBox(height: 2),
                    
                    // Date
                    Text(
                      'วันที่เก็บ: ${_formatDate(item.shippedAt)}',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Status Badge & Arrow
              Column(
                children: [
                  Icon(
                    Icons.chevron_right,
                    color: Colors.white.withOpacity(0.5),
                    size: 24,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

}