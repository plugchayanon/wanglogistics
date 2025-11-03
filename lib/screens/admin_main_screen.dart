import 'package:flutter/material.dart';
import '../widgets/common/glass_widgets.dart';
import '../widgets/common/app_drawer.dart';
import '../widgets/chat/chat_icon_widget.dart';
import '../screens/admin/admin_dashboard_tab.dart';
import '../widgets/tabs/pickup_tab.dart';
import '../widgets/tabs/shipping_tab.dart';
import '../models/member.dart';
import '../models/tab_item.dart';
import '../services/auth_state_service.dart';
import 'auth/login_screen.dart';

class AdminMainScreen extends StatefulWidget {
  final Member member;

  const AdminMainScreen({super.key, required this.member});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> with SingleTickerProviderStateMixin {
  final AuthStateService _authStateService = AuthStateService();
  late TabController _tabController;
  int _currentIndex = 0;
  late List<TabItem> _tabs;

  @override
  void initState() {
    super.initState();
    
    // Admin-specific tabs with additional management features
    _tabs = [
      TabItem(
        label: 'แดชบอร์ด',
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        screen: AdminDashboardTab(member: widget.member),
      ),
      TabItem(
        label: 'จัดการ Pickup',
        icon: Icons.local_shipping_outlined,
        activeIcon: Icons.local_shipping,
        screen: PickupTab(member: widget.member),
      ),
      TabItem(
        label: 'ติดตามส่ง',
        icon: Icons.delivery_dining_outlined,
        activeIcon: Icons.delivery_dining,
        screen: ShippingTab(member: widget.member),
      ),
      TabItem(
        label: 'รายงาน',
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics,
        screen: AdminDashboardTab(member: widget.member), // จะสร้าง ReportsTab ภายหลัง
      ),
    ];
    
    _tabController = TabController(
      length: _tabs.length,
      vsync: this,
    );
    _tabController.addListener(() {
      setState(() {
        _currentIndex = _tabController.index;
      });
    });

    // Verify admin access
    if (!widget.member.isAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showAccessDeniedDialog();
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showAccessDeniedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.transparent,
        content: GlassContainer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error, color: Colors.red, size: 48),
              const SizedBox(height: 16),
              Text(
                'ไม่มีสิทธิ์เข้าถึง',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'หน้านี้สำหรับผู้ดูแลระบบเท่านั้น',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              GlassButton(
                text: 'กลับสู่หน้าหลัก',
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Helper methods for chat integration
  String _getRoleString() {
    return 'admin';
  }

  String _getDisplayName() {
    return 'Admin ${widget.member.id}';
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.transparent,
        content: GlassContainer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.logout, color: Colors.orangeAccent, size: 48),
              const SizedBox(height: 16),
              Text(
                'ออกจากระบบ',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'คุณต้องการออกจากระบบหรือไม่?',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: GlassButton(
                      text: 'ยกเลิก',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: GlassButton(
                      text: 'ออกจากระบบ',
                      onPressed: () async {
                        Navigator.of(context).pop(); // ปิด dialog
                        
                        // ล็อกเอาท์และล้างข้อมูล
                        await _authStateService.logout();
                        
                        if (mounted) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (context) => const LoginScreen(),
                            ),
                            (route) => false, // ล้าง stack ทั้งหมด
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Redirect if not admin
    if (!widget.member.isAdmin) {
      return Scaffold(
        body: BackgroundGradient(
          child: Center(
            child: GlassContainer(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.admin_panel_settings, 
                      color: Colors.orangeAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      'พื้นที่ผู้ดูแลระบบ',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'คุณไม่มีสิทธิ์เข้าถึงส่วนนี้',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white70,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    GlassButton(
                      text: 'กลับสู่หน้าหลัก',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: BackgroundGradient(
        child: ResponsiveLayout(
          mobile: _buildMobileLayout(),
          tablet: _buildTabletLayout(),
          desktop: _buildDesktopLayout(),
        ),
      ),
    );
  }

  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.admin_panel_settings, 
              color: Colors.orangeAccent, size: 20),
            const SizedBox(width: 8),
            const Text('ADMIN PANEL'),
          ],
        ), 
        centerTitle: true,
        actions: [
          ChatIconWidget(
            currentUserId: widget.member.id,
            currentUserName: _getDisplayName(),
            currentUserRole: _getRoleString(),
          ),
          const SizedBox(width: 12),
        ],
      ),
      drawer: AppDrawer(member: widget.member),
      body: TabBarView(
        controller: _tabController,
        children: _tabs.map((tab) => tab.screen).toList(),
      ),
      bottomNavigationBar: _buildBottomTabBar(),
    );
  }

  Widget _buildTabletLayout() {
    return Row(
      children: [
        SizedBox(width: 300, child: AppDrawer(member: widget.member)),
        Expanded(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.admin_panel_settings, 
                    color: Colors.orangeAccent, size: 24),
                  const SizedBox(width: 8),
                  const Text('ADMIN PANEL'),
                ],
              ),
              centerTitle: true,
              automaticallyImplyLeading: false,
              actions: [
                ChatIconWidget(
                  currentUserId: widget.member.id,
                  currentUserName: _getDisplayName(),
                  currentUserRole: _getRoleString(),
                ),
                IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
              ],
            ),
            body: TabBarView(
              controller: _tabController,
              children: _tabs.map((tab) => tab.screen).toList(),
            ),
            bottomNavigationBar: _buildBottomTabBar(),
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      children: [
        SizedBox(width: 350, child: AppDrawer(member: widget.member)),
        Expanded(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.admin_panel_settings, 
                    color: Colors.orangeAccent, size: 28),
                  const SizedBox(width: 12),
                  const Text('ADMIN PANEL'),
                ],
              ),
              centerTitle: true,
              automaticallyImplyLeading: false,
              actions: [
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orangeAccent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.orangeAccent.withOpacity(0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.admin_panel_settings,
                            size: 16,
                            color: Colors.orangeAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'ID: ${widget.member.id} (Admin)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.orangeAccent,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ChatIconWidget(
                  currentUserId: widget.member.id,
                  currentUserName: _getDisplayName(),
                  currentUserRole: _getRoleString(),
                ),
                IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
              ],
            ),
            body: TabBarView(
              controller: _tabController,
              children: _tabs.map((tab) => tab.screen).toList(),
            ),
            bottomNavigationBar: _buildBottomTabBar(),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomTabBar() {
    // BottomNavigationBar ต้องการอย่างน้อย 2 items
    if (_tabs.length < 2) {
      return const SizedBox.shrink(); // ไม่แสดง bottom navigation ถ้ามี tab น้อยกว่า 2
    }
    
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.3),
            Colors.black.withOpacity(0.6),
          ],
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        border: Border.all(
          color: Colors.orangeAccent.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
              _tabController.animateTo(index);
            });
          },
          selectedItemColor: Colors.orangeAccent,
          unselectedItemColor: Colors.white.withOpacity(0.6),
          selectedFontSize: 12,
          unselectedFontSize: 10,
          items: _tabs.map((tab) {
            final isSelected = _tabs.indexOf(tab) == _currentIndex;
            return BottomNavigationBarItem(
              icon: Icon(
                isSelected ? tab.activeIcon : tab.icon,
                size: isSelected ? 28 : 24,
              ),
              label: tab.label,
            );
          }).toList(),
        ),
      ),
    );
  }
}
