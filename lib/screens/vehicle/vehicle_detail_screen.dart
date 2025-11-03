import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../widgets/common/app_drawer.dart';
import '../../widgets/common/image_viewer_widget.dart';
import '../../models/vehicle.dart';
import '../../models/member.dart';
import 'vehicle_registration_screen.dart';

class VehicleDetailScreen extends StatelessWidget {
  final Vehicle vehicle;
  final Member member;

  const VehicleDetailScreen({
    super.key,
    required this.vehicle,
    required this.member,
  });

  Widget _buildFileCard({
    required String title,
    required String? fileUrl,
    required IconData icon,
    required Color color,
    required BuildContext context,
  }) {
    // ถ้าไม่มี URL หรือเป็น single URL ให้แสดงแบบเดิม
    if (fileUrl == null || !fileUrl.contains(',')) {
      return _buildSingleFileCard(
        title: title,
        fileUrl: fileUrl,
        icon: icon,
        color: color,
        context: context,
      );
    }
    
    // ถ้ามี URL หลายตัว (คั่นด้วย comma)
    List<String> fileUrls = fileUrl.split(',').map((url) => url.trim()).toList();
    return _buildMultipleFilesCard(
      title: title,
      fileUrls: fileUrls,
      icon: icon,
      color: color,
      context: context,
    );
  }

  Widget _buildSingleFileCard({
    required String title,
    required String? fileUrl,
    required IconData icon,
    required Color color,
    required BuildContext context,
  }) {
    return GlassCard(
      onTap: fileUrl != null
          ? () => _openFile(fileUrl, title, context)
          : null,
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: fileUrl != null
                ? color.withOpacity(0.5)
                : Colors.white.withOpacity(0.3),
          ),
        ),
        child: fileUrl != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  children: [
                    _isImageFile(fileUrl)
                        ? Image.network(
                            fileUrl,
                            width: double.infinity,
                            height: double.infinity,
                            fit: BoxFit.cover,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Center(
                                child: CircularProgressIndicator(
                                  color: color,
                                  value: loadingProgress.expectedTotalBytes != null
                                      ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                      : null,
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return _buildFilePreview(fileUrl, color);
                            },
                          )
                        : _buildFilePreview(fileUrl, color),
                    // Overlay with tap hint
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          color: Colors.black.withOpacity(0.1),
                        ),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isImageFile(fileUrl) ? Icons.zoom_in : Icons.open_in_new,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _isImageFile(fileUrl) ? 'กดเพื่อขยาย' : 'กดเพื่อเปิด',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Status badge
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          icon,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: Colors.white.withOpacity(0.3),
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ไม่มีไฟล์',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildMultipleFilesCard({
    required String title,
    required List<String> fileUrls,
    required IconData icon,
    required Color color,
    required BuildContext context,
  }) {
    return Column(
      children: [
        // Header card showing count
        GlassCard(
          child: Container(
            height: 80,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: color.withOpacity(0.5)),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  margin: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${fileUrls.length} ไฟล์',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.expand_more,
                  color: Colors.white.withOpacity(0.7),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Individual file cards
        ...fileUrls.asMap().entries.map((entry) {
          int index = entry.key;
          String fileUrl = entry.value;
          String fileName = _getFileName(fileUrl);
          bool isImage = _isImageFile(fileUrl);
          
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              onTap: () => _openFile(fileUrl, '$title ${index + 1}', context),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: color.withOpacity(0.2),
                  child: Icon(
                    isImage ? Icons.image : Icons.description,
                    color: color,
                    size: 20,
                  ),
                ),
                title: Text(
                  fileName.isEmpty ? '$title ${index + 1}' : fileName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  isImage ? 'รูปภาพ' : 'เอกสาร',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 12,
                  ),
                ),
                trailing: Icon(
                  isImage ? Icons.zoom_in : Icons.open_in_new,
                  color: Colors.white.withOpacity(0.7),
                  size: 20,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildFilePreview(String fileUrl, Color color) {
    String fileName = _getFileName(fileUrl);
    String extension = _getFileExtension(fileUrl);
    
    return Container(
      color: color.withOpacity(0.1),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            _getFileIcon(extension),
            color: color,
            size: 40,
          ),
          const SizedBox(height: 8),
          Text(
            fileName.isEmpty ? 'เอกสาร' : fileName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            extension.toUpperCase(),
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  bool _isImageFile(String? url) {
    if (url == null) return false;
    String extension = _getFileExtension(url).toLowerCase();
    return ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'].contains(extension);
  }

  String _getFileName(String url) {
    try {
      Uri uri = Uri.parse(url);
      String path = uri.path;
      return path.split('/').last;
    } catch (e) {
      return '';
    }
  }

  String _getFileExtension(String url) {
    String fileName = _getFileName(url);
    if (fileName.contains('.')) {
      return fileName.split('.').last;
    }
    return '';
  }

  IconData _getFileIcon(String extension) {
    switch (extension.toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
        return Icons.description;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
        return Icons.image;
      default:
        return Icons.insert_drive_file;
    }
  }

  Future<void> _openFile(String fileUrl, String title, BuildContext context) async {
    if (_isImageFile(fileUrl)) {
      // เปิดรูปภาพใน ImageViewer
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ImageViewerWidget(
            imageUrl: fileUrl,
            title: title,
          ),
        ),
      );
    } else {
      // เปิดไฟล์ด้วย browser หรือ app ที่เกี่ยวข้อง
      try {
        final Uri url = Uri.parse(fileUrl);
        if (await canLaunchUrl(url)) {
          await launchUrl(url, mode: LaunchMode.externalApplication);
        } else {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ไม่สามารถเปิดไฟล์ได้'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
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

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F2027),
            Color(0xFF203A43),
            Color(0xFF2C5364),
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        drawer: AppDrawer(member: member),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            vehicle.licenseNumber,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () {
              // กลับไปหน้า VehicleListScreen
              Navigator.pop(context);
            },
          ),
          actions: [
            // แสดงปุ่ม Edit เฉพาะ admin เท่านั้น
            if (member.isAdmin)
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.white),
                onPressed: () async {
                  // เปิดหน้าแก้ไขข้อมูลรถ
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => VehicleRegistrationScreen(
                        member: member,
                        vehicle: vehicle, // ส่งข้อมูลรถเพื่อแก้ไข
                      ),
                    ),
                  );
                  
                  // หากมีการอัปเดต ให้รีเฟรชหน้าหรือแสดงข้อความ
                  if (result == true) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('ข้อมูลถูกอัปเดตแล้ว กรุณารีเฟรชรายการรถ'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                },
                tooltip: 'แก้ไขข้อมูลรถ',
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Vehicle Info Header
                GlassContainer(
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.directions_car,
                          color: Colors.white,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vehicle.licenseNumber,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (vehicle.vehicleType != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.blue.withOpacity(0.5),
                                  ),
                                ),
                                child: Text(
                                  vehicle.vehicleType!,
                                  style: const TextStyle(
                                    color: Colors.lightBlueAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            Text(
                              'เพิ่มโดย: ID ${vehicle.createdBy}',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'วันที่เพิ่ม: ${_formatDate(vehicle.createdAt)}',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.7),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Documents Section
                const Text(
                  'เอกสารประกอบ',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                // Registration Document
                const Text(
                  'สำเนาทะเบียนรถ',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _buildFileCard(
                  title: 'สำเนาทะเบียนรถ',
                  fileUrl: vehicle.registrationImageUrl,
                  icon: Icons.description,
                  color: Colors.green,
                  context: context,
                ),

                const SizedBox(height: 16),

                // Compulsory Insurance
                const Text(
                  'พ.ร.บ.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _buildFileCard(
                  title: 'พ.ร.บ.',
                  fileUrl: vehicle.compulsoryInsuranceImageUrl,
                  icon: Icons.security,
                  color: Colors.blue,
                  context: context,
                ),

                const SizedBox(height: 16),

                // Car Insurance
                const Text(
                  'ประกันรถยนต์',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _buildFileCard(
                  title: 'ประกันรถยนต์',
                  fileUrl: vehicle.carInsuranceImageUrl,
                  icon: Icons.shield,
                  color: Colors.orange,
                  context: context,
                ),

                const SizedBox(height: 32),

                // Summary Card
                GlassContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'สรุปเอกสาร',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildSummaryRow(
                        'สำเนาทะเบียนรถ',
                        vehicle.registrationImageUrl != null,
                        Icons.description,
                        Colors.green,
                      ),
                      _buildSummaryRow(
                        'พ.ร.บ.',
                        vehicle.compulsoryInsuranceImageUrl != null,
                        Icons.security,
                        Colors.blue,
                      ),
                      _buildSummaryRow(
                        'ประกันรถยนต์',
                        vehicle.carInsuranceImageUrl != null,
                        Icons.shield,
                        Colors.orange,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String title, bool hasDocument, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            icon,
            color: hasDocument ? color : Colors.grey,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 14,
              ),
            ),
          ),
          Icon(
            hasDocument ? Icons.check_circle : Icons.cancel,
            color: hasDocument ? Colors.green : Colors.red,
            size: 20,
          ),
        ],
      ),
    );
  }
}
