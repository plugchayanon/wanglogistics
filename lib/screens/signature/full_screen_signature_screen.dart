import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// หน้าจอลายเซ็นแบบ Full Screen
class FullScreenSignatureScreen extends StatefulWidget {
  const FullScreenSignatureScreen({super.key});

  @override
  State<FullScreenSignatureScreen> createState() => _FullScreenSignatureScreenState();
}

class _FullScreenSignatureScreenState extends State<FullScreenSignatureScreen> {
  final List<Offset?> _points = <Offset?>[];
  final GlobalKey _signatureKey = GlobalKey();
  bool _isCapturing = false;

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // เมื่อผู้ใช้กด back จะส่งค่า null กลับไป
        if (mounted && context.mounted && Navigator.canPop(context)) {
          Navigator.of(context).pop(null);
          return false; // ป้องกันไม่ให้ pop อัตโนมัติ เพราะเราได้ pop เองแล้ว
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text(
            'ลายเซ็น',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          leading: IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () {
              // กดปุ่มปิดจะส่งค่า null กลับไป
              if (mounted && Navigator.canPop(context)) {
                Navigator.of(context).pop(null);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: _points.isNotEmpty ? _clearSignature : null,
              child: Text(
                'ลบ',
                style: TextStyle(
                  color: _points.isNotEmpty ? Colors.red : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              onPressed: _points.isNotEmpty && !_isCapturing ? _saveSignature : null,
              child: Text(
                'บันทึก',
                style: TextStyle(
                  color: _points.isNotEmpty && !_isCapturing ? Colors.green : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        body: Container(
          width: double.infinity,
          height: double.infinity,
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: RepaintBoundary(
            key: _signatureKey,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: CustomPaint(
                painter: _SignaturePainter(_points),
                child: GestureDetector(
                  onPanUpdate: (details) {
                    if (_isCapturing) return;
                    setState(() {
                      RenderBox renderBox = context.findRenderObject() as RenderBox;
                      Offset localPosition = renderBox.globalToLocal(details.globalPosition);
                      
                      // ปรับ offset ให้อยู่ภายในขอบเขต signature pad
                      final adjustedPosition = Offset(
                        localPosition.dx.clamp(0.0, renderBox.size.width),
                        localPosition.dy.clamp(0.0, renderBox.size.height),
                      );
                      _points.add(adjustedPosition);
                    });
                  },
                  onPanEnd: (details) {
                    if (_isCapturing) return;
                    _points.add(null); // null เพื่อแยกเส้น
                  },
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _points.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.gesture,
                                  size: 80,
                                  color: Colors.grey[400],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'วาดลายเซ็นของคุณที่นี่',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'ใช้นิ้วหรือปากกาสไตลัสวาดลายเซ็น',
                                  style: TextStyle(
                                    color: Colors.grey[500],
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ), // ปิด Scaffold
    ); // ปิด WillPopScope
  }

  void _clearSignature() {
    setState(() {
      _points.clear();
    });
  }

  Future<void> _saveSignature() async {
    if (_isCapturing || _points.isEmpty) return;

    setState(() {
      _isCapturing = true;
    });

    try {
      // รอให้ UI update ก่อน capture
      await Future.delayed(const Duration(milliseconds: 50));

      final RenderRepaintBoundary? boundary =
          _signatureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;

      if (boundary == null) {
        if (mounted) {
          _showErrorSnackBar('ไม่สามารถค้นหา signature pad ได้');
        }
        return;
      }

      if (boundary.debugNeedsPaint) {
        await Future.delayed(const Duration(milliseconds: 100));
      }

      // สร้างภาพจาก signature pad
      final ui.Image image = await boundary.toImage(
        pixelRatio: 3.0, // ความละเอียดสูงสำหรับการ export
      );

      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (byteData != null) {
        final Uint8List imageBytes = byteData.buffer.asUint8List();
        print('Signature captured: ${imageBytes.length} bytes');
        
        // ตรวจสอบว่า imageBytes มีข้อมูลจริง
        if (imageBytes.isNotEmpty) {
          print('Signature data is valid, returning to parent');
          // ตรวจสอบว่า context ยังใช้ได้หรือไม่ก่อนใช้ Navigator
          if (mounted && context.mounted && Navigator.canPop(context)) {
            Navigator.of(context).pop(imageBytes);
            return;
          } else {
            print('Cannot pop - context not available');
          }
        } else {
          print('Signature data is empty');
          if (mounted && context.mounted) {
            _showErrorSnackBar('ลายเซ็นไม่มีข้อมูล');
          }
        }
      } else {
        print('ByteData is null');
        if (mounted && context.mounted) {
          _showErrorSnackBar('ไม่สามารถบันทึกลายเซ็นได้');
        }
      }
    } catch (e) {
      print('Error capturing signature: $e');
      if (mounted) {
        _showErrorSnackBar('เกิดข้อผิดพลาด: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted && context.mounted) {
      try {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      } catch (e) {
        print('Error showing snackbar: $e');
      }
    }
  }
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;

  _SignaturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    Paint paint = Paint()
      ..color = Colors.black
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}