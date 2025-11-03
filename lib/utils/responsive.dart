import 'package:flutter/material.dart';

class Responsive {
  final BuildContext context;

  Responsive(this.context);

  // ✅ ขนาดหน้าจอ
  double get width => MediaQuery.of(context).size.width;
  double get height => MediaQuery.of(context).size.height;

  // ✅ ตรวจสอบประเภทอุปกรณ์
  bool get isMobile => width < 600;
  bool get isTablet => width >= 600 && width < 1024;
  bool get isDesktop => width >= 1024;

  // ✅ Font sizes responsive
  double fontSize(double baseSize) {
    if (isDesktop) return baseSize * 1.3;
    if (isTablet) return baseSize * 1.2;
    return baseSize;
  }

  // ✅ Spacing responsive
  double spacing(double baseSpacing) {
    if (isDesktop) return baseSpacing * 1.5;
    if (isTablet) return baseSpacing * 1.2;
    return baseSpacing;
  }

  // ✅ Icon size responsive
  double iconSize(double baseSize) {
    if (isDesktop) return baseSize * 1.3;
    if (isTablet) return baseSize * 1.15;
    return baseSize;
  }

  // ✅ Padding responsive
  EdgeInsets padding({
    double all = 0,
    double horizontal = 0,
    double vertical = 0,
    double left = 0,
    double right = 0,
    double top = 0,
    double bottom = 0,
  }) {
    if (all > 0) {
      return EdgeInsets.all(spacing(all));
    }
    
    // ถ้ามีการระบุทิศทางเฉพาะ
    if (left > 0 || right > 0 || top > 0 || bottom > 0) {
      return EdgeInsets.only(
        left: spacing(left),
        right: spacing(right),
        top: spacing(top),
        bottom: spacing(bottom),
      );
    }
    
    return EdgeInsets.symmetric(
      horizontal: spacing(horizontal),
      vertical: spacing(vertical),
    );
  }

  // ✅ BorderRadius responsive
  BorderRadius borderRadius(double baseRadius) {
    return BorderRadius.circular(spacing(baseRadius));
  }

  // ✅ SizedBox responsive
  SizedBox heightBox(double baseHeight) {
    return SizedBox(height: spacing(baseHeight));
  }

  SizedBox widthBox(double baseWidth) {
    return SizedBox(width: spacing(baseWidth));
  }
}

// ✅ Extension เพื่อใช้งานง่าย
extension ResponsiveExtension on BuildContext {
  Responsive get responsive => Responsive(this);
  
  // ✅ Shortcut สำหรับ Theme
  TextTheme get textTheme => Theme.of(this).textTheme;
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
}
