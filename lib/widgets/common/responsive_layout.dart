import 'package:flutter/material.dart';

/// Global responsive breakpoints
class ResponsiveBreakpoints {
  static const double mobile = 600;
  static const double tablet = 1200;
  static const double desktop = 1600;

  /// Check if current screen is mobile
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < mobile;
  }

  /// Check if current screen is tablet
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= mobile && width < tablet;
  }

  /// Check if current screen is desktop
  static bool isDesktop(BuildContext context) {
    return MediaQuery.of(context).size.width >= tablet;
  }

  /// Check if current screen is large desktop
  static bool isLargeDesktop(BuildContext context) {
    return MediaQuery.of(context).size.width >= desktop;
  }

  /// Get current device type
  static DeviceType getDeviceType(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < mobile) return DeviceType.mobile;
    if (width < tablet) return DeviceType.tablet;
    if (width < desktop) return DeviceType.desktop;
    return DeviceType.largeDesktop;
  }
}

/// Device type enumeration
enum DeviceType { mobile, tablet, desktop, largeDesktop }

/// Global responsive layout wrapper
class ResponsiveWrapper extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? mobilePadding;
  final EdgeInsetsGeometry? tabletPadding;
  final EdgeInsetsGeometry? desktopPadding;
  final bool useAppBar;
  final String? title;
  final List<Widget>? actions;
  final Widget? drawer;
  final Widget? floatingActionButton;

  const ResponsiveWrapper({
    super.key,
    required this.child,
    this.mobilePadding,
    this.tabletPadding,
    this.desktopPadding,
    this.useAppBar = true,
    this.title,
    this.actions,
    this.drawer,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final deviceType = ResponsiveBreakpoints.getDeviceType(context);

        EdgeInsetsGeometry padding;
        switch (deviceType) {
          case DeviceType.mobile:
            padding = mobilePadding ?? const EdgeInsets.all(16);
            break;
          case DeviceType.tablet:
            padding = tabletPadding ?? const EdgeInsets.all(24);
            break;
          case DeviceType.desktop:
            padding = desktopPadding ?? const EdgeInsets.all(32);
            break;
          case DeviceType.largeDesktop:
            padding =
                desktopPadding ??
                const EdgeInsets.symmetric(horizontal: 64, vertical: 32);
            break;
        }

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
            ),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: useAppBar
                ? AppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    title: title != null
                        ? Text(
                            title!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                    centerTitle: true,
                    actions: actions,
                    iconTheme: const IconThemeData(color: Colors.white),
                  )
                : null,
            drawer: drawer,
            floatingActionButton: floatingActionButton,
            body: SafeArea(
              child: Padding(
                padding: padding,
                child: _buildResponsiveContent(context, deviceType),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildResponsiveContent(BuildContext context, DeviceType deviceType) {
    switch (deviceType) {
      case DeviceType.mobile:
        return child;
      case DeviceType.tablet:
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: child,
          ),
        );
      case DeviceType.desktop:
      case DeviceType.largeDesktop:
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: child,
          ),
        );
    }
  }
}

/// Responsive layout with multiple layouts for different screen sizes
class ResponsiveLayout extends StatelessWidget {
  final Widget mobile;
  final Widget? tablet;
  final Widget? desktop;
  final Widget? largeDesktop;

  const ResponsiveLayout({
    super.key,
    required this.mobile,
    this.tablet,
    this.desktop,
    this.largeDesktop,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final deviceType = ResponsiveBreakpoints.getDeviceType(context);

        switch (deviceType) {
          case DeviceType.mobile:
            return mobile;
          case DeviceType.tablet:
            return tablet ?? mobile;
          case DeviceType.desktop:
            return desktop ?? tablet ?? mobile;
          case DeviceType.largeDesktop:
            return largeDesktop ?? desktop ?? tablet ?? mobile;
        }
      },
    );
  }
}

/// Responsive column count for grid layouts
class ResponsiveGridColumn {
  static int getColumnCount(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 1;
      case DeviceType.tablet:
        return 2;
      case DeviceType.desktop:
        return 3;
      case DeviceType.largeDesktop:
        return 4;
    }
  }
}

/// Responsive spacing helper
class ResponsiveSpacing {
  static double getSpacing(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 8.0;
      case DeviceType.tablet:
        return 12.0;
      case DeviceType.desktop:
        return 16.0;
      case DeviceType.largeDesktop:
        return 20.0;
    }
  }

  static double getPadding(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 16.0;
      case DeviceType.tablet:
        return 24.0;
      case DeviceType.desktop:
        return 32.0;
      case DeviceType.largeDesktop:
        return 40.0;
    }
  }
}

/// Responsive font size helper
class ResponsiveFontSize {
  static double getHeadline(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 24.0;
      case DeviceType.tablet:
        return 28.0;
      case DeviceType.desktop:
        return 32.0;
      case DeviceType.largeDesktop:
        return 36.0;
    }
  }

  static double getTitle(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 18.0;
      case DeviceType.tablet:
        return 20.0;
      case DeviceType.desktop:
        return 22.0;
      case DeviceType.largeDesktop:
        return 24.0;
    }
  }

  static double getBody(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 14.0;
      case DeviceType.tablet:
        return 15.0;
      case DeviceType.desktop:
        return 16.0;
      case DeviceType.largeDesktop:
        return 17.0;
    }
  }
}

/// Responsive card size helper
class ResponsiveCardSize {
  static double getCardHeight(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return 200.0;
      case DeviceType.tablet:
        return 220.0;
      case DeviceType.desktop:
        return 240.0;
      case DeviceType.largeDesktop:
        return 260.0;
    }
  }

  static double getCardWidth(BuildContext context) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return double.infinity;
      case DeviceType.tablet:
        return 300.0;
      case DeviceType.desktop:
        return 350.0;
      case DeviceType.largeDesktop:
        return 400.0;
    }
  }
}
