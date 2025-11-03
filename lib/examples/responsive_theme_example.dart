import 'package:flutter/material.dart';
import '../themes/app_theme.dart';
import '../utils/design_system.dart';

class ResponsiveThemeExample extends StatelessWidget {
  const ResponsiveThemeExample({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: AppTheme.backgroundGradient,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: AppTheme.getResponsivePadding(
              horizontal: 20,
              vertical: 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Section
                Container(
                  width: double.infinity,
                  padding: AppTheme.getResponsivePaddingAll(20),
                  decoration: AppTheme.glassCard,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Responsive Theme Example',
                        style: Theme.of(context).textTheme.displayLarge,
                      ),
                      SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space8)),
                      Text(
                        'ตัวอย่างการใช้ theme แบบ responsive ที่ปรับขนาดตามหน้าจอ',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),

                SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space20)),

                // Font Size Examples
                Container(
                  width: double.infinity,
                  padding: AppTheme.getResponsivePaddingAll(16),
                  decoration: AppTheme.glassCard,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Font Sizes',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space12)),
                      
                      _buildFontExample(context, 'Display Large', Theme.of(context).textTheme.displayLarge!),
                      _buildFontExample(context, 'Headline Medium', Theme.of(context).textTheme.headlineMedium!),
                      _buildFontExample(context, 'Title Large', Theme.of(context).textTheme.titleLarge!),
                      _buildFontExample(context, 'Body Large', Theme.of(context).textTheme.bodyLarge!),
                      _buildFontExample(context, 'Body Medium', Theme.of(context).textTheme.bodyMedium!),
                      _buildFontExample(context, 'Label Small', Theme.of(context).textTheme.labelSmall!),
                    ],
                  ),
                ),

                SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space20)),

                // Screen Size Info
                Container(
                  width: double.infinity,
                  padding: AppTheme.getResponsivePaddingAll(16),
                  decoration: AppTheme.glassCard,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Screen Information',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space12)),
                      
                      _buildInfoRow(context, 'Screen Width', '${MediaQuery.of(context).size.width.toStringAsFixed(0)}px'),
                      _buildInfoRow(context, 'Screen Height', '${MediaQuery.of(context).size.height.toStringAsFixed(0)}px'),
                      _buildInfoRow(context, 'Is Small Screen', AppTheme.isSmallScreen(context).toString()),
                      _buildInfoRow(context, 'Is Medium Screen', AppTheme.isMediumScreen(context).toString()),
                      _buildInfoRow(context, 'Is Large Screen', AppTheme.isLargeScreen(context).toString()),
                      _buildInfoRow(context, 'Responsive Columns', AppTheme.getResponsiveColumns(context).toString()),
                    ],
                  ),
                ),

                SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space20)),

                // Responsive Grid Example
                Container(
                  width: double.infinity,
                  padding: AppTheme.getResponsivePaddingAll(16),
                  decoration: AppTheme.glassCard,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Responsive Grid',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space12)),
                      
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: AppTheme.getResponsiveColumns(context),
                          crossAxisSpacing: DesignSystem.responsiveSpacing(context, DesignSystem.space12),
                          mainAxisSpacing: DesignSystem.responsiveSpacing(context, DesignSystem.space12),
                          childAspectRatio: 3,
                        ),
                        itemCount: 6,
                        itemBuilder: (context, index) => Container(
                          decoration: AppTheme.glassCardWithRadius(8),
                          child: Center(
                            child: Text(
                              'Grid ${index + 1}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: DesignSystem.responsiveSpacing(context, DesignSystem.space20)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFontExample(BuildContext context, String label, TextStyle style) {
    return Padding(
      padding: EdgeInsets.only(bottom: DesignSystem.responsiveSpacing(context, DesignSystem.space8)),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              'ขนาดฟอนต์ ${style.fontSize?.toStringAsFixed(1)}',
              style: style,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: DesignSystem.responsiveSpacing(context, 6.0)),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
