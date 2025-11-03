import 'package:flutter/material.dart';
import 'glass_widgets.dart';

/// Base responsive screen class for easy implementation
abstract class ResponsiveScreen extends StatelessWidget {
  const ResponsiveScreen({super.key});

  /// Title for the screen
  String get title;
  
  /// Whether to show app bar
  bool get useAppBar => true;
  
  /// App bar actions
  List<Widget>? get actions => null;
  
  /// Drawer widget
  Widget? get drawer => null;
  
  /// Floating action button
  Widget? get floatingActionButton => null;

  /// Build mobile layout (required)
  Widget buildMobileLayout(BuildContext context);
  
  /// Build tablet layout (optional, falls back to mobile)
  Widget buildTabletLayout(BuildContext context) => buildMobileLayout(context);
  
  /// Build desktop layout (optional, falls back to tablet)
  Widget buildDesktopLayout(BuildContext context) => buildTabletLayout(context);

  @override
  Widget build(BuildContext context) {
    return ResponsiveWrapper(
      title: title,
      useAppBar: useAppBar,
      actions: actions,
      drawer: drawer,
      floatingActionButton: floatingActionButton,
      child: ResponsiveLayout(
        mobile: buildMobileLayout(context),
        tablet: buildTabletLayout(context),
        desktop: buildDesktopLayout(context),
      ),
    );
  }
}

/// Example implementation of ResponsiveScreen
class ExampleResponsiveScreen extends ResponsiveScreen {
  const ExampleResponsiveScreen({super.key});

  @override
  String get title => 'Example Screen';

  @override
  List<Widget>? get actions => [
    IconButton(
      onPressed: () {},
      icon: const Icon(Icons.refresh, color: Colors.white),
    ),
  ];

  @override
  Widget buildMobileLayout(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          GlassContainer(
            child: Text(
              'Mobile Layout',
              style: TextStyle(
                color: Colors.white,
                fontSize: ResponsiveFontSize.getTitle(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: ResponsiveSpacing.getSpacing(context)),
          // Add more widgets...
        ],
      ),
    );
  }

  @override
  Widget buildTabletLayout(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          GlassContainer(
            padding: EdgeInsets.all(ResponsiveSpacing.getPadding(context)),
            child: Text(
              'Tablet Layout',
              style: TextStyle(
                color: Colors.white,
                fontSize: ResponsiveFontSize.getTitle(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: ResponsiveSpacing.getSpacing(context)),
          // Grid or multi-column layout for tablet
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: ResponsiveGridColumn.getColumnCount(context),
              crossAxisSpacing: ResponsiveSpacing.getSpacing(context),
              mainAxisSpacing: ResponsiveSpacing.getSpacing(context),
            ),
            itemCount: 4,
            itemBuilder: (context, index) {
              return GlassContainer(
                child: Text(
                  'Item $index',
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget buildDesktopLayout(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sidebar
        Expanded(
          flex: 1,
          child: GlassContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Desktop Sidebar',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: ResponsiveFontSize.getTitle(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: ResponsiveSpacing.getSpacing(context)),
                const Text(
                  'Navigation or summary content here',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
        
        SizedBox(width: ResponsiveSpacing.getSpacing(context)),
        
        // Main content
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            child: Column(
              children: [
                GlassContainer(
                  child: Text(
                    'Desktop Main Content',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: ResponsiveFontSize.getTitle(context),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(height: ResponsiveSpacing.getSpacing(context)),
                // More content...
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Quick responsive helper functions
class ResponsiveHelper {
  /// Quick check if mobile
  static bool isMobile(BuildContext context) => ResponsiveBreakpoints.isMobile(context);
  
  /// Quick check if tablet
  static bool isTablet(BuildContext context) => ResponsiveBreakpoints.isTablet(context);
  
  /// Quick check if desktop
  static bool isDesktop(BuildContext context) => ResponsiveBreakpoints.isDesktop(context);
  
  /// Get appropriate widget based on screen size
  static Widget responsive({
    required BuildContext context,
    required Widget mobile,
    Widget? tablet,
    Widget? desktop,
  }) {
    return ResponsiveLayout(
      mobile: mobile,
      tablet: tablet,
      desktop: desktop,
    );
  }
  
  /// Get appropriate value based on screen size
  static T value<T>({
    required BuildContext context,
    required T mobile,
    T? tablet,
    T? desktop,
  }) {
    final deviceType = ResponsiveBreakpoints.getDeviceType(context);
    switch (deviceType) {
      case DeviceType.mobile:
        return mobile;
      case DeviceType.tablet:
        return tablet ?? mobile;
      case DeviceType.desktop:
      case DeviceType.largeDesktop:
        return desktop ?? tablet ?? mobile;
    }
  }
}
