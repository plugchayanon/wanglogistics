import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Global QR Scanner Screen สำหรับสแกน QR Code ทั่วไป
class GlobalQRScannerScreen extends StatefulWidget {
  final Function(String) onQRScanned;

  const GlobalQRScannerScreen({super.key, required this.onQRScanned});

  @override
  State<GlobalQRScannerScreen> createState() => _GlobalQRScannerScreenState();
}

class _GlobalQRScannerScreenState extends State<GlobalQRScannerScreen> {
  MobileScannerController? cameraController;
  bool isFlashOn = false;
  bool _isDisposed = false;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  void _initializeCamera() async {
    try {
      cameraController = MobileScannerController(
        facing: CameraFacing.back,
        torchEnabled: false,
      );

      if (mounted && !_isDisposed) {
        setState(() {});
      }
    } catch (e) {
      print('Error initializing camera: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถเปิดกล้องได้: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopScanning();
    cameraController?.dispose();
    cameraController = null;
    super.dispose();
  }

  void _stopScanning() {
    if (cameraController != null && !_isDisposed) {
      try {
        cameraController!.stop();
      } catch (e) {
        print('Error stopping camera: $e');
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isDisposed || _isScanning) return;

    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {
        _isScanning = true;

        // Stop the camera before navigation
        _stopScanning();

        // Call the callback with scanned data
        widget.onQRScanned(barcode.rawValue!);

        // Close the scanner screen safely
        if (mounted && !_isDisposed) {
          Navigator.pop(context);
        }
        break;
      }
    }
  }

  void _toggleFlash() async {
    if (cameraController == null || _isDisposed) return;

    try {
      await cameraController!.toggleTorch();
      if (mounted && !_isDisposed) {
        setState(() {
          isFlashOn = !isFlashOn;
        });
      }
    } catch (e) {
      print('Error toggling flash: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ไม่สามารถเปิด/ปิดแฟลชได้'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        _stopScanning();
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: Text('สแกน QR Code', style: TextStyle(color: Colors.white)),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: Icon(
                isFlashOn ? Icons.flash_off : Icons.flash_on,
                color: Colors.white,
              ),
              onPressed: _toggleFlash,
            ),
          ],
        ),
        body: Column(
          children: [
            // Instructions
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.black87,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.qr_code_scanner,
                        color: Colors.orange,
                        size: 24,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'สแกน QR Code ใดก็ได้',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    'ระบบจะตรวจสอบและทำเครื่องหมายโดยอัตโนมัติ',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),

            // QR Scanner View
            Expanded(
              flex: 4,
              child: Stack(
                children: [
                  // Show camera only if controller is initialized
                  if (cameraController != null && !_isDisposed)
                    MobileScanner(
                      controller: cameraController!,
                      onDetect: _onDetect,
                      errorBuilder: (context, error) {
                        return Container(
                          color: Colors.black,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.error, color: Colors.red, size: 64),
                                SizedBox(height: 16),
                                Text(
                                  'ไม่สามารถเปิดกล้องได้',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                  ),
                                ),
                                Text(
                                  'กรุณาตรวจสอบสิทธิ์การใช้งานกล้อง',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                                SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text('กลับ'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  else
                    // Loading state while initializing camera
                    Container(
                      color: Colors.black,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.orange),
                            SizedBox(height: 16),
                            Text(
                              'กำลังเปิดกล้อง...',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Overlay frame - only show when camera is ready
                  if (cameraController != null && !_isDisposed)
                    Center(
                      child: Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.orange, width: 4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Instructions
            Expanded(
              flex: 1,
              child: Container(
                color: Colors.black87,
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_scanner, color: Colors.orange, size: 48),
                    SizedBox(height: 8),
                    Text(
                      'วาง QR Code ในกรอบเพื่อสแกน',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'การสแกนจะทำงานโดยอัตโนมัติ',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}