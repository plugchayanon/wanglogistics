import 'package:flutter/material.dart';
import '../../models/timeline_entry.dart';
import '../../services/timeline_service.dart';
import '../../widgets/common/glass_widgets.dart';

class TimelineDisplayWidget extends StatefulWidget {
  final String? employeeId;
  final TimelineStatus? filterStatus;
  final bool showToday;

  const TimelineDisplayWidget({
    super.key,
    this.employeeId,
    this.filterStatus,
    this.showToday = true,
  });

  @override
  State<TimelineDisplayWidget> createState() => _TimelineDisplayWidgetState();
}

class _TimelineDisplayWidgetState extends State<TimelineDisplayWidget> {
  final TimelineService _timelineService = TimelineService();
  List<TimelineEntry> _timelineEntries = [];
  Map<String, int> _stats = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadTimelineData();
  }

  @override
  void didUpdateWidget(TimelineDisplayWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.employeeId != widget.employeeId ||
        oldWidget.filterStatus != widget.filterStatus ||
        oldWidget.showToday != widget.showToday) {
      _loadTimelineData();
    }
  }

  Future<void> _loadTimelineData() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      List<TimelineEntry> entries;
      
      if (widget.showToday) {
        entries = await _timelineService.getTodayTimeline(
          employeeId: widget.employeeId,
          status: widget.filterStatus,
        );
      } else {
        // สำหรับอนาคต: สามารถเพิ่มช่วงวันที่อื่นๆ ได้
        entries = await _timelineService.getTodayTimeline(
          employeeId: widget.employeeId,
          status: widget.filterStatus,
        );
      }

      final stats = await _timelineService.getTimelineStats(
        employeeId: widget.employeeId,
      );

      if (mounted) {
        setState(() {
          _timelineEntries = entries;
          _stats = stats;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error loading timeline data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStatsHeader(),
        const SizedBox(height: 16),
        _buildTimelineList(),
      ],
    );
  }

  Widget _buildStatsHeader() {
    return GlassContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timeline, color: Colors.white70, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Timeline กิจกรรม',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (_isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                  ),
                )
              else
                IconButton(
                  onPressed: _loadTimelineData,
                  icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // Stats badges
          Wrap(
            spacing: 8,
            children: [
              _buildStatBadge(
                '📦 รับพัสดุ',
                _stats['pickup'] ?? 0,
                Colors.blue,
              ),
              _buildStatBadge(
                '🚚 จัดส่ง',
                _stats['shipping'] ?? 0,
                Colors.purple,
              ),
              _buildStatBadge(
                '✅ ส่งสำเร็จ',
                _stats['delivered'] ?? 0,
                Colors.green,
              ),
              _buildStatBadge(
                '📋 รวม',
                _stats['total'] ?? 0,
                Colors.orange,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildTimelineList() {
    if (_isLoading && _timelineEntries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
          ),
        ),
      );
    }

    if (_timelineEntries.isEmpty) {
      return GlassContainer(
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(Icons.timeline_outlined, color: Colors.white54, size: 48),
                SizedBox(height: 12),
                Text(
                  'ยังไม่มีกิจกรรมในวันนี้',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
                SizedBox(height: 4),
                Text(
                  'กิจกรรมจะแสดงขึ้นเมื่อมีการดำเนินการ',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _timelineEntries.length,
      itemBuilder: (context, index) {
        final entry = _timelineEntries[index];
        return _buildTimelineItem(entry, index);
      },
    );
  }

  Widget _buildTimelineItem(TimelineEntry entry, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline indicator
          Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _getStatusColor(entry.status).withOpacity(0.2),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _getStatusColor(entry.status),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Text(
                    entry.status.emoji,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              if (index < _timelineEntries.length - 1)
                Container(
                  width: 2,
                  height: 40,
                  color: _getStatusColor(entry.status).withOpacity(0.3),
                ),
            ],
          ),
          
          const SizedBox(width: 12),
          
          // Content
          Expanded(
            child: GlassContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.store, color: Colors.white70, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.customerName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusColor(entry.status).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          entry.status.displayName,
                          style: TextStyle(
                            color: _getStatusColor(entry.status),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 6),
                  
                  Text(
                    entry.statusDescription,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  Row(
                    children: [
                      Icon(Icons.access_time, color: Colors.white54, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        _formatTime(entry.timestamp),
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                      const SizedBox(width: 12),
                      Icon(Icons.location_on, color: Colors.white54, size: 12),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          entry.locationDisplay,
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  
                  if (entry.note != null && entry.note!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.note, color: Colors.white54, size: 12),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              entry.note!,
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  
                  // แสดงรูปภาพ (ถ้ามี)
                  if (entry.photos != null && entry.photos!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.photo_library, color: Colors.white54, size: 12),
                              const SizedBox(width: 6),
                              Text(
                                'รูปภาพ (${entry.photos!.length})',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 60,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: entry.photos!.length,
                              itemBuilder: (context, photoIndex) {
                                return Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 2,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: GestureDetector(
                                      onTap: () => _showImageDialog(entry.photos![photoIndex]),
                                      child: Image.network(
                                        entry.photos![photoIndex],
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return Container(
                                            color: Colors.grey.withOpacity(0.3),
                                            child: const Icon(
                                              Icons.error,
                                              color: Colors.white54,
                                              size: 20,
                                            ),
                                          );
                                        },
                                        loadingBuilder: (context, child, loadingProgress) {
                                          if (loadingProgress == null) return child;
                                          return Container(
                                            color: Colors.grey.withOpacity(0.3),
                                            child: const Center(
                                              child: SizedBox(
                                                width: 20,
                                                height: 20,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white54,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  
                  // แสดงลายเซ็น (ถ้ามี)
                  if (entry.signatureUrl != null && entry.signatureUrl!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.edit, color: Colors.white54, size: 12),
                              const SizedBox(width: 6),
                              const Text(
                                'ลายเซ็นผู้รับ',
                                style: TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () => _showImageDialog(entry.signatureUrl!),
                            child: Container(
                              width: double.infinity,
                              height: 80,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 2,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: Image.network(
                                  entry.signatureUrl!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.grey.withOpacity(0.3),
                                      child: const Icon(
                                        Icons.error,
                                        color: Colors.white54,
                                        size: 30,
                                      ),
                                    );
                                  },
                                  loadingBuilder: (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      color: Colors.grey.withOpacity(0.3),
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white54,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(TimelineStatus status) {
    switch (status) {
      case TimelineStatus.pickup:
        return Colors.blue;
      case TimelineStatus.shipping:
        return Colors.purple;
      case TimelineStatus.delivered:
        return Colors.green;
    }
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inMinutes < 1) {
      return 'เมื่อกี้';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else {
      return '${dateTime.day}/${dateTime.month} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    }
  }

  // แสดงรูปภาพในขนาดใหญ่
  void _showImageDialog(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            width: double.infinity,
            height: double.infinity,
            child: InteractiveViewer(
              child: Center(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error,
                            color: Colors.white,
                            size: 50,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'ไม่สามารถโหลดรูปภาพได้',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    );
                  },
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      padding: const EdgeInsets.all(50),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}