import 'package:flutter/material.dart';
import '../../utils/design_system.dart';
import '../../themes/app_theme.dart';

/// 🎨 Example Widget - Responsive Design Showcase
/// 
/// ตัวอย่างการใช้งาน DesignSystem แบบเต็มรูปแบบ
/// แสดงวิธีสร้าง UI ที่ responsive และ consistent

class ResponsiveExampleWidget extends StatelessWidget {
  const ResponsiveExampleWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: AppTheme.backgroundGradient,
        child: SafeArea(
          child: Padding(
            padding: DesignSystem.responsivePadding(
              context,
              all: DesignSystem.space24,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ============================================================
                  // 📝 Typography Examples
                  // ============================================================
                  _buildSection(
                    context,
                    title: 'Typography Scale',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Display Large',
                          style: DesignSystem.displayLarge(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Display Medium',
                          style: DesignSystem.displayMedium(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Display Small',
                          style: DesignSystem.displaySmall(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
                        
                        Text(
                          'Headline Large',
                          style: DesignSystem.headlineLarge(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Headline Medium',
                          style: DesignSystem.headlineMedium(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Headline Small',
                          style: DesignSystem.headlineSmall(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
                        
                        Text(
                          'Title Large',
                          style: DesignSystem.titleLarge(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Title Medium',
                          style: DesignSystem.titleMedium(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Title Small',
                          style: DesignSystem.titleSmall(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
                        
                        Text(
                          'Body Large - Regular paragraph text that is easy to read',
                          style: DesignSystem.bodyLarge(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Body Medium - Default body text for most content',
                          style: DesignSystem.bodyMedium(context),
                        ),
                        SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                        
                        Text(
                          'Body Small - Smaller text for captions and notes',
                          style: DesignSystem.bodySmall(context),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 32)),
                  
                  // ============================================================
                  // 📐 Spacing Examples
                  // ============================================================
                  _buildSection(
                    context,
                    title: 'Spacing System',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSpacingExample(context, 'Space 4', DesignSystem.space4),
                        _buildSpacingExample(context, 'Space 8', DesignSystem.space8),
                        _buildSpacingExample(context, 'Space 12', DesignSystem.space12),
                        _buildSpacingExample(context, 'Space 16', DesignSystem.space16),
                        _buildSpacingExample(context, 'Space 24', DesignSystem.space24),
                        _buildSpacingExample(context, 'Space 32', DesignSystem.space32),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 32)),
                  
                  // ============================================================
                  // 🎯 Responsive Grid
                  // ============================================================
                  _buildSection(
                    context,
                    title: 'Responsive Grid Layout',
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: DesignSystem.responsiveGridColumns(
                          context,
                          mobileColumns: 1,
                          tabletColumns: 2,
                          desktopColumns: 3,
                          desktopLargeColumns: 4,
                        ),
                        crossAxisSpacing: DesignSystem.responsiveSpacing(context, 16),
                        mainAxisSpacing: DesignSystem.responsiveSpacing(context, 16),
                        childAspectRatio: 1.5,
                      ),
                      itemCount: 6,
                      itemBuilder: (context, index) {
                        return Container(
                          padding: DesignSystem.responsivePadding(
                            context,
                            all: DesignSystem.space16,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.glassColor,
                            borderRadius: BorderRadius.circular(
                              DesignSystem.responsiveRadius(
                                context,
                                DesignSystem.radiusMedium,
                              ),
                            ),
                            border: Border.all(
                              color: AppTheme.glassBorder,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              'Item ${index + 1}',
                              style: DesignSystem.titleMedium(context),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 32)),
                  
                  // ============================================================
                  // 📱 Screen Size Info
                  // ============================================================
                  _buildSection(
                    context,
                    title: 'Current Screen Info',
                    child: Container(
                      padding: DesignSystem.responsivePadding(
                        context,
                        all: DesignSystem.space16,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.glassColor,
                        borderRadius: BorderRadius.circular(
                          DesignSystem.responsiveRadius(
                            context,
                            DesignSystem.radiusMedium,
                          ),
                        ),
                        border: Border.all(color: AppTheme.glassBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoRow(
                            context,
                            'Screen Type',
                            DesignSystem.getScreenType(context).toString().split('.').last,
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                          
                          _buildInfoRow(
                            context,
                            'Scale Factor',
                            DesignSystem.getScaleFactor(context).toStringAsFixed(2),
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                          
                          _buildInfoRow(
                            context,
                            'Screen Width',
                            '${MediaQuery.of(context).size.width.toStringAsFixed(0)}px',
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                          
                          _buildInfoRow(
                            context,
                            'Grid Columns',
                            DesignSystem.responsiveGridColumns(context).toString(),
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                          
                          _buildInfoRow(
                            context,
                            'Is Mobile',
                            DesignSystem.isMobile(context).toString(),
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                          
                          _buildInfoRow(
                            context,
                            'Is Tablet',
                            DesignSystem.isTablet(context).toString(),
                          ),
                          SizedBox(height: DesignSystem.responsiveSpacing(context, 8)),
                          
                          _buildInfoRow(
                            context,
                            'Is Desktop',
                            DesignSystem.isDesktop(context).toString(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  SizedBox(height: DesignSystem.responsiveSpacing(context, 32)),
                  
                  // ============================================================
                  // 🎨 Icon Sizes
                  // ============================================================
                  _buildSection(
                    context,
                    title: 'Icon Sizes',
                    child: Row(
                      children: [
                        _buildIconExample(
                          context,
                          'Small',
                          DesignSystem.iconSizeSmall,
                        ),
                        SizedBox(width: DesignSystem.responsiveSpacing(context, 16)),
                        
                        _buildIconExample(
                          context,
                          'Medium',
                          DesignSystem.iconSizeMedium,
                        ),
                        SizedBox(width: DesignSystem.responsiveSpacing(context, 16)),
                        
                        _buildIconExample(
                          context,
                          'Large',
                          DesignSystem.iconSizeLarge,
                        ),
                        SizedBox(width: DesignSystem.responsiveSpacing(context, 16)),
                        
                        _buildIconExample(
                          context,
                          'XLarge',
                          DesignSystem.iconSizeXLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  
  // ============================================================
  // Helper Methods
  // ============================================================
  
  Widget _buildSection(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: DesignSystem.responsivePadding(
        context,
        all: DesignSystem.space20,
      ),
      decoration: AppTheme.glassContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: DesignSystem.headlineMedium(context),
          ),
          SizedBox(height: DesignSystem.responsiveSpacing(context, 16)),
          child,
        ],
      ),
    );
  }
  
  Widget _buildSpacingExample(
    BuildContext context,
    String label,
    double space,
  ) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: DesignSystem.responsiveSpacing(context, 8),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: DesignSystem.bodyMedium(context),
            ),
          ),
          Container(
            height: 20,
            width: DesignSystem.responsiveSpacing(context, space),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.5),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          SizedBox(width: DesignSystem.responsiveSpacing(context, 8)),
          Text(
            '${space.toStringAsFixed(0)}px',
            style: DesignSystem.bodySmall(context),
          ),
        ],
      ),
    );
  }
  
  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: DesignSystem.bodyMedium(context, color: AppTheme.textSecondary),
        ),
        Text(
          value,
          style: DesignSystem.bodyMedium(context, color: AppTheme.textPrimary),
        ),
      ],
    );
  }
  
  Widget _buildIconExample(
    BuildContext context,
    String label,
    double size,
  ) {
    return Column(
      children: [
        Icon(
          Icons.star,
          size: DesignSystem.responsiveIconSize(context, size),
          color: AppTheme.textPrimary,
        ),
        SizedBox(height: DesignSystem.responsiveSpacing(context, 4)),
        Text(
          label,
          style: DesignSystem.bodySmall(context),
        ),
      ],
    );
  }
}
