import 'package:flutter/material.dart';
import '../../themes/app_theme.dart';
import '../../models/fuel_report.dart';
import 'fuel_image_viewer.dart';

class FuelRecordImagesRow extends StatelessWidget {
  final FuelReport report;

  const FuelRecordImagesRow({
    Key? key,
    required this.report,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // กรองรูปภาพที่มีข้อมูล (ไม่ null และไม่ empty)
    final List<ImageInfo> availableImages = _getAvailableImages();

    if (availableImages.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.grey.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              color: Colors.grey,
              size: 20,
            ),
            SizedBox(width: 8),
            Text(
              'ไม่มีรูปภาพ',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppTheme.primaryColor.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.image_outlined,
                color: AppTheme.primaryColor,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                'รูปภาพ (${availableImages.length} รูป)',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => _showAllImages(context, availableImages),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'ดูทั้งหมด',
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: availableImages.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final imageInfo = availableImages[index];
                return _buildImageThumbnail(context, imageInfo, availableImages);
              },
            ),
          ),
        ],
      ),
    );
  }

  List<ImageInfo> _getAvailableImages() {
    final List<ImageInfo> images = [];
    
    // ตรวจสอบรูปปั๊มน้ำมัน/เครื่องปั๊ม (fuelImageUrl)
    if (report.fuelImageUrl.isNotEmpty) {
      images.add(ImageInfo(
        url: report.fuelImageUrl,
        label: 'ปั๊มน้ำมัน',
        icon: Icons.local_gas_station,
        color: Colors.blue,
      ));
    }
    
    // ตรวจสอบรูปหมายเลขปั๊ม (optional)
    if (report.pumpNumberImageUrl != null && report.pumpNumberImageUrl!.isNotEmpty) {
      images.add(ImageInfo(
        url: report.pumpNumberImageUrl!,
        label: 'หมายเลขปั๊ม',
        icon: Icons.numbers,
        color: Colors.teal,
      ));
    }
    
    // ตรวจสอบรูปใบเสร็จ (optional)
    if (report.receiptImageUrl != null && report.receiptImageUrl!.isNotEmpty) {
      images.add(ImageInfo(
        url: report.receiptImageUrl!,
        label: 'ใบเสร็จ',
        icon: Icons.receipt_long,
        color: Colors.green,
      ));
    }
    
    // ตรวจสอบรูปไมล์
    if (report.mileageImageUrl.isNotEmpty) {
      images.add(ImageInfo(
        url: report.mileageImageUrl,
        label: 'ไมล์รถ',
        icon: Icons.speed,
        color: Colors.orange,
      ));
    }
    
    // ตรวจสอบรูปรถ (optional)
    if (report.carImageUrl != null && report.carImageUrl!.isNotEmpty) {
      images.add(ImageInfo(
        url: report.carImageUrl!,
        label: 'รถ',
        icon: Icons.directions_car,
        color: Colors.purple,
      ));
    }
    
    return images;
  }

  Widget _buildImageThumbnail(BuildContext context, ImageInfo imageInfo, List<ImageInfo> allImages) {
    return GestureDetector(
      onTap: () => _showImageViewer(context, imageInfo.url, imageInfo.label),
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: imageInfo.color.withOpacity(0.3),
            width: 2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              // รูปภาพ
              RepaintBoundary(
                child: Image.network(
                  imageInfo.url,
                  key: ValueKey('thumbnail_${imageInfo.url}'),
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  cacheWidth: 120, // จำกัดขนาด cache
                  cacheHeight: 120,
                  gaplessPlayback: false, // ประหยัด memory
                  filterQuality: FilterQuality.low, // ลดคุณภาพสำหรับ thumbnail
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      color: Colors.grey.withOpacity(0.2),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(imageInfo.color),
                          ),
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.grey.withOpacity(0.2),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.broken_image,
                          color: imageInfo.color.withOpacity(0.7),
                          size: 20,
                        ),
                        Text(
                          'ไม่พบรูป',
                          style: TextStyle(
                            color: imageInfo.color.withOpacity(0.7),
                            fontSize: 8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              
              // ไอคอนประเภทรูป
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: imageInfo.color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(
                    imageInfo.icon,
                    color: Colors.white,
                    size: 12,
                  ),
                ),
              ),
              
              // ป้ายชื่อประเภท
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(6),
                      bottomRight: Radius.circular(6),
                    ),
                  ),
                  child: Text(
                    imageInfo.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showImageViewer(BuildContext context, String imageUrl, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FuelImageViewer(
          imageUrl: imageUrl,
          title: title,
        ),
      ),
    );
  }

  void _showAllImages(BuildContext context, List<ImageInfo> images) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 500),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.9),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.collections,
                      color: AppTheme.primaryColor,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'รูปภาพทั้งหมด (${images.length} รูป)',
                      style: TextStyle(
                        color: AppTheme.primaryColor,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Grid รูปภาพ
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1,
                    ),
                    itemCount: images.length,
                    itemBuilder: (context, index) {
                      final imageInfo = images[index];
                      return GestureDetector(
                        onTap: () {
                          Navigator.pop(context);
                          _showImageViewer(context, imageInfo.url, imageInfo.label);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: imageInfo.color.withOpacity(0.5),
                              width: 2,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Stack(
                              children: [
                                // รูปภาพ
                                RepaintBoundary(
                                  child: Image.network(
                                    imageInfo.url,
                                    key: ValueKey('grid_${imageInfo.url}'),
                                    width: double.infinity,
                                    height: double.infinity,
                                    fit: BoxFit.cover,
                                    cacheWidth: 300, // จำกัดขนาด cache สำหรับ grid view
                                    cacheHeight: 300,
                                    gaplessPlayback: false,
                                    filterQuality: FilterQuality.medium,
                                    loadingBuilder: (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Container(
                                        color: Colors.grey.withOpacity(0.2),
                                        child: Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 3,
                                            valueColor: AlwaysStoppedAnimation<Color>(imageInfo.color),
                                          ),
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stackTrace) => Container(
                                      color: Colors.grey.withOpacity(0.2),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.broken_image,
                                            color: imageInfo.color.withOpacity(0.7),
                                            size: 40,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'ไม่พบรูป',
                                            style: TextStyle(
                                              color: imageInfo.color.withOpacity(0.7),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                
                                // ป้ายประเภท
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: imageInfo.color,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          imageInfo.icon,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          imageInfo.label,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// คลาสช่วยเก็บข้อมูลรูปภาพ
class ImageInfo {
  final String url;
  final String label;
  final IconData icon;
  final Color color;

  ImageInfo({
    required this.url,
    required this.label,
    required this.icon,
    required this.color,
  });
}