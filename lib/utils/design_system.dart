import 'package:flutter/material.dart';

/// 🎨 Professional Design System
/// 
/// ระบบออกแบบที่สมบูรณ์แบบ รองรับ:
/// - Responsive Typography (ขนาดตัวอักษรเท่ากันทุกหน้า)
/// - Adaptive Spacing (ระยะห่างยืดหยุ่นตามหน้าจอ)
/// - Consistent Colors (สีที่สอดคล้องกันทั้งแอพ)
/// - Flexible Layout (Layout ปรับขนาดอัตโนมัติ)

class DesignSystem {
  
  // ============================================================
  // 📐 Screen Size Breakpoints (ตามมาตรฐาน Material Design)
  // ============================================================
  
  static const double breakpointMobile = 600.0;      // 0-599px = Mobile
  static const double breakpointTablet = 840.0;      // 600-839px = Tablet
  static const double breakpointDesktop = 1200.0;    // 840-1199px = Desktop Small
  static const double breakpointDesktopLarge = 1600.0; // 1200+ = Desktop Large
  
  // Base width สำหรับ scale calculation (iPhone 11 Pro)
  static const double baseWidth = 375.0;
  static const double baseHeight = 812.0;
  
  // ============================================================
  // 📱 Screen Type Detection
  // ============================================================
  
  static ScreenType getScreenType(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    
    if (width < breakpointMobile) {
      return ScreenType.mobile;
    } else if (width < breakpointTablet) {
      return ScreenType.tablet;
    } else if (width < breakpointDesktop) {
      return ScreenType.desktop;
    } else {
      return ScreenType.desktopLarge;
    }
  }
  
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < breakpointMobile;
  }
  
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= breakpointMobile && width < breakpointTablet;
  }
  
  static bool isDesktop(BuildContext context) {
    return MediaQuery.of(context).size.width >= breakpointTablet;
  }
  
  // ============================================================
  // 📏 Responsive Scale Factor
  // ============================================================
  
  /// คำนวณ scale factor จากขนาดหน้าจอ
  static double getScaleFactor(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenType = getScreenType(context);
    
    // Scale factor แตกต่างกันตามประเภทหน้าจอ
    switch (screenType) {
      case ScreenType.mobile:
        // Mobile: scale ตามความกว้าง (0.85-1.1)
        return (screenWidth / baseWidth).clamp(0.85, 1.1);
        
      case ScreenType.tablet:
        // Tablet: scale ช้าลง (0.9-1.2)
        return (screenWidth / baseWidth).clamp(0.9, 1.2);
        
      case ScreenType.desktop:
        // Desktop: scale ช้าลงอีก (0.95-1.3)
        return (screenWidth / baseWidth).clamp(0.95, 1.3);
        
      case ScreenType.desktopLarge:
        // Large Desktop: จำกัด scale สูงสุด
        return (screenWidth / baseWidth).clamp(1.0, 1.4);
    }
  }
  
  // ============================================================
  // 📝 Typography - Responsive Font Sizes
  // ============================================================
  
   /// Base font sizes (ตามมาตรฐาน Material Design 3)
  static const double fontSizeDisplayLarge = 14.0;   // Display Large
  static const double fontSizeDisplayMedium = 14.0;  // Display Medium
  static const double fontSizeDisplaySmall = 14.0;   // Display Small
  
  static const double fontSizeHeadlineLarge = 14.0;  // Headline Large
  static const double fontSizeHeadlineMedium = 14.0; // Headline Medium
  static const double fontSizeHeadlineSmall = 14.0;  // Headline Small
  
  static const double fontSizeTitleLarge = 14.0;     // Title Large
  static const double fontSizeTitleMedium = 14.0;    // Title Medium
  static const double fontSizeTitleSmall = 14.0;     // Title Small
  
  static const double fontSizeBodyLarge = 14.0;      // Body Large
  static const double fontSizeBodyMedium = 14.0;     // Body Medium
  static const double fontSizeBodySmall = 14.0;      // Body Small
  
  static const double fontSizeLabelLarge = 14.0;     // Label Large
  static const double fontSizeLabelMedium = 14.0;    // Label Medium
  static const double fontSizeLabelSmall = 14.0;     // Label Small
  
  
  /// คำนวณขนาดตัวอักษรแบบ responsive
  static double responsiveFontSize(
    BuildContext context,
    double baseSize, {
    double? minSize,
    double? maxSize,
  }) {
    final scaleFactor = getScaleFactor(context);
    final calculatedSize = baseSize * scaleFactor;
    
    // Apply min/max constraints
    if (minSize != null && calculatedSize < minSize) {
      return minSize;
    }
    if (maxSize != null && calculatedSize > maxSize) {
      return maxSize;
    }
    
    return calculatedSize;
  }
  
  // ============================================================
  // 📐 Spacing - Responsive Measurements
  // ============================================================
  
  /// Base spacing units (ทวีคูณของ 4 ตามมาตรฐาน Material Design)
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;
  static const double space48 = 48.0;
  static const double space56 = 56.0;
  static const double space64 = 64.0;
  
  /// คำนวณ spacing แบบ responsive
  static double responsiveSpacing(
    BuildContext context,
    double baseSpacing, {
    double minSpacing = 0.0,
    double? maxSpacing,
  }) {
    final scaleFactor = getScaleFactor(context);
    final calculatedSpacing = baseSpacing * scaleFactor;
    
    if (maxSpacing != null && calculatedSpacing > maxSpacing) {
      return maxSpacing;
    }
    if (calculatedSpacing < minSpacing) {
      return minSpacing;
    }
    
    return calculatedSpacing;
  }
  
  // ============================================================
  // 🔄 Border Radius - Responsive Corners
  // ============================================================
  
  /// Base border radius values
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusXLarge = 20.0;
  static const double radiusXXLarge = 24.0;
  
  /// คำนวณ border radius แบบ responsive
  static double responsiveRadius(
    BuildContext context,
    double baseRadius, {
    double minRadius = 0.0,
    double? maxRadius,
  }) {
    final screenType = getScreenType(context);
    
    // Radius scale น้อยกว่า font/spacing
    double scaleFactor;
    switch (screenType) {
      case ScreenType.mobile:
        scaleFactor = 1.0;
        break;
      case ScreenType.tablet:
        scaleFactor = 1.1;
        break;
      case ScreenType.desktop:
      case ScreenType.desktopLarge:
        scaleFactor = 1.2;
        break;
    }
    
    final calculatedRadius = baseRadius * scaleFactor;
    
    if (maxRadius != null && calculatedRadius > maxRadius) {
      return maxRadius;
    }
    if (calculatedRadius < minRadius) {
      return minRadius;
    }
    
    return calculatedRadius;
  }
  
  // ============================================================
  // 📦 EdgeInsets Helpers - Responsive Padding/Margin
  // ============================================================
  
  static EdgeInsets responsivePadding(
    BuildContext context, {
    double? all,
    double? horizontal,
    double? vertical,
    double? left,
    double? top,
    double? right,
    double? bottom,
  }) {
    if (all != null) {
      final spacing = responsiveSpacing(context, all);
      return EdgeInsets.all(spacing);
    }
    
    return EdgeInsets.only(
      left: responsiveSpacing(context, left ?? horizontal ?? 0),
      top: responsiveSpacing(context, top ?? vertical ?? 0),
      right: responsiveSpacing(context, right ?? horizontal ?? 0),
      bottom: responsiveSpacing(context, bottom ?? vertical ?? 0),
    );
  }
  
  static EdgeInsets responsiveSymmetric(
    BuildContext context, {
    double horizontal = 0.0,
    double vertical = 0.0,
  }) {
    return EdgeInsets.symmetric(
      horizontal: responsiveSpacing(context, horizontal),
      vertical: responsiveSpacing(context, vertical),
    );
  }
  
  // ============================================================
  // 🎨 Icon Sizes - Responsive Icons
  // ============================================================
  
  /// Base icon sizes
  static const double iconSizeSmall = 16.0;
  static const double iconSizeMedium = 16.0;
  static const double iconSizeLarge = 16.0;
  static const double iconSizeXLarge = 16.0;
  
  static double responsiveIconSize(
    BuildContext context,
    double baseSize, {
    double? minSize,
    double? maxSize,
  }) {
    final scaleFactor = getScaleFactor(context);
    final calculatedSize = baseSize * scaleFactor;
    
    if (minSize != null && calculatedSize < minSize) {
      return minSize;
    }
    if (maxSize != null && calculatedSize > maxSize) {
      return maxSize;
    }
    
    return calculatedSize;
  }
  
  // ============================================================
  // 🎯 Grid Layout - Responsive Columns
  // ============================================================
  
  static int responsiveGridColumns(BuildContext context, {
    int mobileColumns = 1,
    int tabletColumns = 2,
    int desktopColumns = 3,
    int desktopLargeColumns = 4,
  }) {
    final screenType = getScreenType(context);
    
    switch (screenType) {
      case ScreenType.mobile:
        return mobileColumns;
      case ScreenType.tablet:
        return tabletColumns;
      case ScreenType.desktop:
        return desktopColumns;
      case ScreenType.desktopLarge:
        return desktopLargeColumns;
    }
  }
  
  // ============================================================
  // 📊 Responsive Values - Generic Helper
  // ============================================================
  
  /// เลือกค่าตามขนาดหน้าจอ
  static T responsiveValue<T>(
    BuildContext context, {
    required T mobile,
    T? tablet,
    T? desktop,
    T? desktopLarge,
  }) {
    final screenType = getScreenType(context);
    
    switch (screenType) {
      case ScreenType.mobile:
        return mobile;
      case ScreenType.tablet:
        return tablet ?? mobile;
      case ScreenType.desktop:
        return desktop ?? tablet ?? mobile;
      case ScreenType.desktopLarge:
        return desktopLarge ?? desktop ?? tablet ?? mobile;
    }
  }
  
  // ============================================================
  // 🎨 TextStyle Helpers - Pre-configured Responsive Styles
  // ============================================================
  
  static TextStyle displayLarge(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeDisplayLarge, minSize: 40.0, maxSize: 64.0),
      fontWeight: FontWeight.bold,
      color: color,
      height: 1.2,
    );
  }
  
  static TextStyle displayMedium(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeDisplayMedium, minSize: 36.0, maxSize: 52.0),
      fontWeight: FontWeight.bold,
      color: color,
      height: 1.2,
    );
  }
  
  static TextStyle displaySmall(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeDisplaySmall, minSize: 28.0, maxSize: 42.0),
      fontWeight: FontWeight.bold,
      color: color,
      height: 1.3,
    );
  }
  
  static TextStyle headlineLarge(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeHeadlineLarge, minSize: 24.0, maxSize: 38.0),
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.3,
    );
  }
  
  static TextStyle headlineMedium(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeHeadlineMedium, minSize: 20.0, maxSize: 34.0),
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.3,
    );
  }
  
  static TextStyle headlineSmall(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeHeadlineSmall, minSize: 18.0, maxSize: 30.0),
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.4,
    );
  }
  
  static TextStyle titleLarge(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeTitleLarge, minSize: 18.0, maxSize: 26.0),
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.4,
    );
  }
  
  static TextStyle titleMedium(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeTitleMedium, minSize: 14.0, maxSize: 20.0),
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.4,
    );
  }
  
  static TextStyle titleSmall(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeTitleSmall, minSize: 12.0, maxSize: 18.0),
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.4,
    );
  }
  
  static TextStyle bodyLarge(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeBodyLarge, minSize: 14.0, maxSize: 20.0),
      fontWeight: FontWeight.normal,
      color: color,
      height: 1.5,
    );
  }
  
  static TextStyle bodyMedium(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeBodyMedium, minSize: 12.0, maxSize: 18.0),
      fontWeight: FontWeight.normal,
      color: color,
      height: 1.5,
    );
  }
  
  static TextStyle bodySmall(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeBodySmall, minSize: 10.0, maxSize: 16.0),
      fontWeight: FontWeight.normal,
      color: color,
      height: 1.5,
    );
  }
  
  static TextStyle labelLarge(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeLabelLarge, minSize: 12.0, maxSize: 18.0),
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.4,
      letterSpacing: 0.1,
    );
  }
  
  static TextStyle labelMedium(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeLabelMedium, minSize: 10.0, maxSize: 16.0),
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.4,
      letterSpacing: 0.5,
    );
  }
  
  static TextStyle labelSmall(BuildContext context, {Color? color}) {
    return TextStyle(
      fontSize: responsiveFontSize(context, fontSizeLabelSmall, minSize: 9.0, maxSize: 14.0),
      fontWeight: FontWeight.w500,
      color: color,
      height: 1.4,
      letterSpacing: 0.5,
    );
  }
}

/// Screen type enumeration
enum ScreenType {
  mobile,
  tablet,
  desktop,
  desktopLarge,
}

// ============================================================
// 🎯 Extension สำหรับ BuildContext - ใช้งานง่าย
// ============================================================

extension DesignSystemExtension on BuildContext {
  // Responsive spacing helpers
  double get space4 => DesignSystem.responsiveSpacing(this, DesignSystem.space4);
  double get space8 => DesignSystem.responsiveSpacing(this, DesignSystem.space8);
  double get space12 => DesignSystem.responsiveSpacing(this, DesignSystem.space12);
  double get space16 => DesignSystem.responsiveSpacing(this, DesignSystem.space16);
  double get space20 => DesignSystem.responsiveSpacing(this, DesignSystem.space20);
  double get space24 => DesignSystem.responsiveSpacing(this, DesignSystem.space24);
  double get space32 => DesignSystem.responsiveSpacing(this, DesignSystem.space32);
  double get space48 => DesignSystem.responsiveSpacing(this, DesignSystem.space48);
  double get space64 => DesignSystem.responsiveSpacing(this, DesignSystem.space64);
  
  // SizedBox helpers
  SizedBox heightBox(double height) => SizedBox(height: DesignSystem.responsiveSpacing(this, height));
  SizedBox widthBox(double width) => SizedBox(width: DesignSystem.responsiveSpacing(this, width));
  
  // Screen type checks
  bool get isMobile => DesignSystem.isMobile(this);
  bool get isTablet => DesignSystem.isTablet(this);
  bool get isDesktop => DesignSystem.isDesktop(this);
  
  // Padding helpers
  EdgeInsets paddingAll(double value) => EdgeInsets.all(DesignSystem.responsiveSpacing(this, value));
  EdgeInsets paddingSymmetric({double horizontal = 0, double vertical = 0}) => EdgeInsets.symmetric(
    horizontal: DesignSystem.responsiveSpacing(this, horizontal),
    vertical: DesignSystem.responsiveSpacing(this, vertical),
  );
  EdgeInsets paddingOnly({double left = 0, double top = 0, double right = 0, double bottom = 0}) => EdgeInsets.only(
    left: DesignSystem.responsiveSpacing(this, left),
    top: DesignSystem.responsiveSpacing(this, top),
    right: DesignSystem.responsiveSpacing(this, right),
    bottom: DesignSystem.responsiveSpacing(this, bottom),
  );
}
