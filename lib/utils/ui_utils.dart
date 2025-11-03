import 'package:flutter/material.dart';

/// Utility class for common UI operations
class UIUtils {
  /// Hide the keyboard by removing focus from the current field
  static void hideKeyboard(BuildContext context) {
    FocusScope.of(context).unfocus();
  }
  
  /// Hide keyboard and show success message after QR scan
  static void onQRScanComplete(BuildContext context, String scannedData) {
    // Hide keyboard immediately
    hideKeyboard(context);
    
    // Show success feedback
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✅ สแกน QR Code สำเร็จ: $scannedData'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}