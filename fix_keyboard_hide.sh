#!/bin/bash

# Script สำหรับแก้ไขการซ่อนคีย์บอร์ดหลังสแกน QR เสร็จสิ้น
# เพิ่มการซ่อนคีย์บอร์ดในฟังก์ชัน _onDetect ของทั้ง QRScannerScreen และ SearchQRScannerScreen

echo "การแก้ไขการซ่อนคีย์บอร์ดหลังสแกน QR เสร็จสิ้น"
echo "============================================="

echo "1. สร้างไฟล์ UIUtils สำเร็จแล้ว"
echo "2. เพิ่ม import UIUtils ในไฟล์ pickup_tab.dart สำเร็จแล้ว"
echo "3. เปลี่ยนการใช้งานใน callback functions สำเร็จแล้ว"

echo ""
echo "สำหรับการแก้ไขฟังก์ชัน _onDetect ใน QR Scanner classes:"
echo "กรุณาแก้ไขด้วยตนเองในจุดต่อไปนี้:"
echo ""
echo "ใน class _QRScannerScreenState (บรรทัดประมาณ 1500):"
echo "เพิ่ม 'UIUtils.hideKeyboard(context);' หลังจาก '_isScanning = true;'"
echo ""
echo "ใน class _SearchQRScannerScreenState (บรรทัดประมาณ 1780):"
echo "เพิ่ม 'UIUtils.hideKeyboard(context);' หลังจาก '_isScanning = true;'"
echo ""
echo "ตัวอย่างการแก้ไข:"
echo "  if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {"
echo "    _isScanning = true;"
echo "    "
echo "    // Hide keyboard immediately after scanning"
echo "    UIUtils.hideKeyboard(context);"
echo "    "
echo "    // Stop the camera before navigation"
echo "    _stopScanning();"
echo "    ..."
echo ""
echo "4. การแก้ไขใน shipping_tab.dart (ถ้ามี):"
echo "เปลี่ยน FocusScope.of(context).unfocus() เป็น UIUtils.hideKeyboard(context)"