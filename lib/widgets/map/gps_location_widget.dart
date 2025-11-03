import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/fuel_report.dart';

class GPSLocationWidget extends StatefulWidget {
  final FuelReport record;
  final double height;
  final bool showFullMap;
  final bool showMapActions;

  const GPSLocationWidget({
    super.key,
    required this.record,
    this.height = 100,
    this.showFullMap = false,
    this.showMapActions = true,
  });
  
  @override
  State<GPSLocationWidget> createState() => _GPSLocationWidgetState();
}

class _GPSLocationWidgetState extends State<GPSLocationWidget> {

  Future<void> _openInGoogleMaps() async {
    if (widget.record.latitude != null && widget.record.longitude != null) {
      final url = 'https://www.google.com/maps/search/?api=1&query=${widget.record.latitude},${widget.record.longitude}';
      try {
        if (await canLaunchUrl(Uri.parse(url))) {
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ไม่สามารถเปิด Google Maps ได้'),
                backgroundColor: Colors.red,
              ),
            );
          }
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
    print('GPSLocationWidget: Building widget for record with lat: ${widget.record.latitude}, lng: ${widget.record.longitude}');
    
    if (widget.record.latitude == null || widget.record.longitude == null) {
      print('GPSLocationWidget: No GPS coordinates available');
      return _buildNoLocationWidget();
    }

    // แสดงปุ่มเพื่อเปิด Google Maps แทนการแสดง preview
    return _buildGoogleMapsButton();
  }

  String _buildStaticMapUrl() {
    const apiKey = 'AIzaSyDielh4GcYaeCIbL-Sh24S1jhFvHdhlORY';
    const mapWidth = 300;
    const mapHeight = 200;
    const zoom = 15;
    
    final lat = widget.record.latitude;
    final lng = widget.record.longitude;
    
    return 'https://maps.googleapis.com/maps/api/staticmap?'
           'center=${lat},${lng}&'
           'zoom=$zoom&'
           'size=${mapWidth}x$mapHeight&'
           'markers=color:red%7Clabel:A%7C${lat},${lng}&'
           'key=$apiKey';
  }

  Widget _buildGoogleMapsButton() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withOpacity(0.3)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.green.withOpacity(0.1),
            Colors.blue.withOpacity(0.1),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _openInGoogleMaps,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Address (if available) - แสดงแค่บรรทัดเดียว
                if (widget.record.locationAddress != null && 
                    widget.record.locationAddress!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      widget.record.locationAddress!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                
                // Google Maps Static Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: widget.height - 60,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Stack(
                      children: [
                        // Map Image
                        Positioned.fill(
                          child: Image.network(
                            _buildStaticMapUrl(),
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                color: Colors.grey.withOpacity(0.2),
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.grey.withOpacity(0.2),
                                child: const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.error_outline,
                                        color: Colors.white60,
                                        size: 24,
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'ไม่สามารถโหลดแผนที่',
                                        style: TextStyle(
                                          color: Colors.white60,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        
                        // Overlay button - positioned at bottom
                        Positioned(
                          bottom: 8,
                          left: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.green,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 4,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.launch,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'เปิดใน Google Maps',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildNoLocationWidget() {
    return Container(
      width: double.infinity,
      height: widget.height,
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.location_off,
            color: Colors.grey,
            size: 32,
          ),
          SizedBox(height: 8),
          Text(
            'ไม่มีข้อมูลตำแหน่ง GPS',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'การบันทึกนี้ไม่มีการเก็บพิกัด GPS',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    super.dispose();
  }
}