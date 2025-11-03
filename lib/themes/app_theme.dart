import 'package:flutter/material.dart';
import '../utils/design_system.dart';

/// 🎨 Professional App Theme
/// 
/// Theme ที่ออกแบบมาอย่างมืออาชีพ รองรับ:
/// - Responsive Typography (ขนาดตัวอักษรปรับตามหน้าจอ)
/// - Consistent Spacing (ระยะห่างเท่ากันทุกหน้า)
/// - Adaptive Layout (Layout ยืดหยุ่นตามอุปกรณ์)
/// - Glass Morphism Design (ดีไซน์แก้วสไตล์โมเดิร์น)

class AppTheme {
  // ============================================================
  // 🎨 Color System - MoonlitAsteroid Gradient
  // ============================================================
  
  // Gradient colors from uigradients
  static const Color _primaryGradientStart = Color(0xFF0F2027);
  static const Color _primaryGradientMiddle = Color(0xFF203A43);
  static const Color _primaryGradientEnd = Color(0xFF2C5364);

  // Glass effect colors
  static const Color _glassColor = Color(0x20FFFFFF);
  static const Color _glassBorder = Color(0x40FFFFFF);
  static const Color _textPrimary = Color(0xFFFFFFFF);
  static const Color _textSecondary = Color(0xB3FFFFFF);

  // ============================================================
  // 🔄 Responsive Helper Methods (Backward Compatibility)
  // ============================================================
  
  /// ใช้ DesignSystem สำหรับการคำนวณ responsive values
  static double getResponsiveFontSize(BuildContext context, double defaultSize, double minSize) {
    return DesignSystem.responsiveFontSize(context, defaultSize, minSize: minSize);
  }

  static double getResponsiveSpacingWithContext(BuildContext context, double baseSpacing) {
    return DesignSystem.responsiveSpacing(context, baseSpacing);
  }

  static double getResponsiveRadiusWithContext(BuildContext context, double baseRadius) {
    return DesignSystem.responsiveRadius(context, baseRadius);
  }

  // ============================================================
  // 📐 Static Theme Configuration (No Context Required)
  // ============================================================
  
  static ThemeData theme(BuildContext context) {
    // ใช้ DesignSystem สำหรับ responsive values
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primarySwatch: Colors.blue,
      scaffoldBackgroundColor: Colors.transparent,
      
      // AppBar Theme
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: _textPrimary,
          // ขนาดตัวอักษรแบบยืดหยุ่นตามหน้าจอ
          fontSize: DesignSystem.responsiveFontSize(
            context,
            DesignSystem.fontSizeTitleMedium,
            minSize: 14,
            maxSize: 22,
          ),
          fontWeight: FontWeight.w600,
        ),
        iconTheme: const IconThemeData(color: _textPrimary),
      ),

      // Text Theme - ใช้ค่า base จาก DesignSystem
      textTheme: TextTheme(
        displayLarge: DesignSystem.displayLarge(context, color: _textPrimary),
        displayMedium: DesignSystem.displayMedium(context, color: _textPrimary),
        displaySmall: DesignSystem.displaySmall(context, color: _textPrimary),
        headlineLarge: DesignSystem.headlineLarge(context, color: _textPrimary),
        headlineMedium: DesignSystem.headlineMedium(context, color: _textPrimary),
        headlineSmall: DesignSystem.headlineSmall(context, color: _textPrimary),
        titleLarge: DesignSystem.titleLarge(context, color: _textPrimary),
        titleMedium: DesignSystem.titleMedium(context, color: _textPrimary),
        titleSmall: DesignSystem.titleSmall(context, color: _textPrimary),
        bodyLarge: DesignSystem.bodyLarge(context, color: _textPrimary),
        bodyMedium: DesignSystem.bodyMedium(context, color: _textPrimary),
        bodySmall: DesignSystem.bodySmall(context, color: _textSecondary),
        labelLarge: DesignSystem.labelLarge(context, color: _textPrimary),
        labelMedium: DesignSystem.labelMedium(context, color: _textPrimary),
        labelSmall: DesignSystem.labelSmall(context, color: _textSecondary),
      ),

      // Input Decoration Theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _glassColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
          ),
          borderSide: const BorderSide(color: _glassBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
          ),
          borderSide: const BorderSide(color: _glassBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
          ),
          borderSide: const BorderSide(color: _textPrimary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
          ),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        labelStyle: const TextStyle(color: _textSecondary),
        hintStyle: const TextStyle(color: _textSecondary),
      ),

      // Elevated Button Theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _glassColor,
          foregroundColor: _textPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              DesignSystem.responsiveRadius(context, DesignSystem.radiusMedium),
            ),
            side: const BorderSide(color: _glassBorder, width: 1),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: DesignSystem.responsiveSpacing(context, DesignSystem.space24),
            vertical: DesignSystem.responsiveSpacing(context, DesignSystem.space12),
          ),
        ),
      ),

      // Drawer Theme
      drawerTheme: const DrawerThemeData(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),

      // Icon Theme
      iconTheme: const IconThemeData(color: _textPrimary),
    );
  }

  // ============================================================
  // 🎨 Decorations - Glass Morphism Effects
  // ============================================================
  
  // Background Gradient
  static BoxDecoration get backgroundGradient {
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          _primaryGradientStart,
          _primaryGradientMiddle,
          _primaryGradientEnd,
        ],
      ),
    );
  }

  // Glass Container Decoration
  static BoxDecoration get glassContainer {
    return BoxDecoration(
      color: _glassColor,
      borderRadius: BorderRadius.circular(DesignSystem.radiusLarge),
      border: Border.all(color: _glassBorder, width: 1),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 10,
          offset: const Offset(0, 5),
        ),
      ],
    );
  }

  // Glass Card Decoration
  static BoxDecoration get glassCard {
    return BoxDecoration(
      color: _glassColor,
      borderRadius: BorderRadius.circular(DesignSystem.radiusMedium),
      border: Border.all(color: _glassBorder, width: 1),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 5,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  // Responsive Glass Card with custom radius
  static BoxDecoration glassCardWithRadius(double radius) {
    return BoxDecoration(
      color: _glassColor,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _glassBorder, width: 1),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 5,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  // ============================================================
  // 📦 EdgeInsets Helpers (Static - No Context)
  // ============================================================
  
  // Responsive padding utilities (ใช้ค่า base)
  static EdgeInsets getResponsivePadding({
    double horizontal = 16.0,
    double vertical = 16.0,
  }) {
    return EdgeInsets.symmetric(
      horizontal: horizontal,
      vertical: vertical,
    );
  }

  static EdgeInsets getResponsivePaddingAll(double padding) {
    return EdgeInsets.all(padding);
  }

  // ============================================================
  // 📱 Screen Utilities (Delegate to DesignSystem)
  // ============================================================
  
  // Screen size utilities
  static bool isSmallScreen(BuildContext context) {
    return DesignSystem.isMobile(context);
  }

  static bool isMediumScreen(BuildContext context) {
    return DesignSystem.isTablet(context);
  }

  static bool isLargeScreen(BuildContext context) {
    return DesignSystem.isDesktop(context);
  }

  // Responsive columns for grid layouts
  static int getResponsiveColumns(BuildContext context) {
    return DesignSystem.responsiveGridColumns(context);
  }

  // ============================================================
  // 🎨 Public Color Constants
  // ============================================================
  
  // Colors
  static const Color primaryColor = _primaryGradientMiddle;
  static const Color glassColor = _glassColor;
  static const Color glassBorder = _glassBorder;
  static const Color textPrimary = _textPrimary;
  static const Color textSecondary = _textSecondary;
}
