import 'package:flutter/material.dart';
import 'package:logistics/widgets/common/glass_widgets.dart';
import '../widgets/common/app_drawer.dart';
import '../widgets/chat/chat_icon_widget.dart';
import '../widgets/tabs/home_tab.dart';
import '../widgets/tabs/pickup_tab.dart';
import '../widgets/tabs/shipping_tab.dart';
import '../widgets/tabs/shipped_data_tab.dart';
import '../screens/qc/qc_tab_screen.dart';
import '../models/member.dart';
import '../models/tab_item.dart';
import '../services/auth_state_service.dart';
import '../services/notification_service.dart';
import 'auth/login_screen.dart';

class MainScreen extends StatefulWidget {
  final Member member;

  const MainScreen({super.key, required this.member});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with SingleTickerProviderStateMixin {
  final AuthStateService _authStateService = AuthStateService();
  final NotificationService _notificationService = NotificationService();
  late TabController _tabController;
  int _currentIndex = 0;
  late List<TabItem> _tabs;

  @override
  void initState() {
    super.initState();
    
    // ✅ ตั้งค่าการแจ้งเตือนสำหรับ user
    _setupUserNotifications();
    
    // User-specific tabs - simplified interface
    _tabs = [
      TabItem(
        label: 'รอ QC',
        icon: Icons.assignment_outlined,
        activeIcon: Icons.assignment,
        screen: QcTabScreen(member: widget.member),
      ),
      TabItem(
        label: 'รอขึ้น',
        icon: Icons.assignment_outlined,
        activeIcon: Icons.assignment,
        screen: HomeTab(member: widget.member),
      ),
      TabItem(
        label: 'Pickup',
        icon: Icons.local_shipping_outlined,
        activeIcon: Icons.local_shipping,
        screen: PickupTab(member: widget.member),
      ),
      TabItem(
        label: 'โอนงาน',
        icon: Icons.local_shipping_outlined,
        activeIcon: Icons.local_shipping,
        screen: ShippedDataTab(member: widget.member),
      ),
      TabItem(
        label: 'กำลังจัดส่ง',
        icon: Icons.delivery_dining_outlined,
        activeIcon: Icons.delivery_dining,
        screen: ShippingTab(member: widget.member),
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

    // Verify user access - redirect admin to admin panel immediately
    if (widget.member.isAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.of(context).pushReplacementNamed(
          '/admin',
          arguments: widget.member,
        );
      });
    }
  }

  // ✅ ตั้งค่าการแจ้งเตือนสำหรับ user
  Future<void> _setupUserNotifications() async {
    print('🔔 Setting up notifications for user: ${widget.member.id}');
    
    try {
      // 💾 บันทึก FCM Token
      await _notificationService.saveFCMTokenToDatabase(widget.member.id);
      print('✅ FCM token saved');
      
      // 📢 Subscribe to general topic
      await _notificationService.subscribeToTopic('logistics_all');
      print('✅ Subscribed to logistics_all topic');
      
      // ⏰ ตั้งการแจ้งเตือนรายวัน
      await _setupDailyNotifications();
      
      print('✅ User notifications setup complete');
      
    } catch (e) {
      print('❌ Error setting up notifications: $e');
    }
  }
  
  // ⏰ ตั้งการแจ้งเตือนรายวัน
  Future<void> _setupDailyNotifications() async {
    // ✅ 1. แจ้งเตือนตอนเช้า 09:00 - อย่าลืมลงเวลาเริ่มงาน
    await _notificationService.scheduleDailyNotification(
      id: 1,
      title: '🚚 แจ้งเตือนตารางเดินรถ',
      body: 'อย่าลืมลงเวลาเริ่มงาน',
      hour: 9,
      minute: 0,
    );
    print('✅ Morning notification scheduled: 09:00');
    
    // ✅ 2. แจ้งเตือนตอนเย็น 21:00 (9 PM) - อย่าลืมลงเวลาจบงาน
    await _notificationService.scheduleDailyNotification(
      id: 2,
      title: '🌙 แจ้งเตือนตารางเดินรถ',
      body: 'อย่าลืมลงเวลาจบงาน',
      hour: 21,
      minute: 0,
    );
    print('✅ Evening notification scheduled: 21:00');
    
    // 📋 ดูรายการแจ้งเตือนที่ตั้งไว้
    final pending = await _notificationService.getPendingNotifications();
    print('📋 Total pending notifications: ${pending.length}');
    for (var notification in pending) {
      print('   - ID: ${notification.id}, Title: ${notification.title}');
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Helper methods for chat integration
  String _getRoleString() {
    return 'user';
  }

  String _getDisplayName() {
    return 'User ${widget.member.id}';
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
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'คุณต้องการออกจากระบบหรือไม่?',
                style: Theme.of(context).textTheme.bodyMedium,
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
    // Redirect if admin
    if (widget.member.isAdmin) {
      return Scaffold(
        body: BackgroundGradient(
          child: Center(
            child: GlassContainer(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person, 
                      color: Colors.lightBlueAccent, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      'พื้นที่ผู้ใช้งาน',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'คุณเป็นผู้ดูแลระบบ กรุณาใช้ Admin Panel',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white70,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    GlassButton(
                      text: 'ไปยัง Admin Panel',
                      onPressed: () => Navigator.of(context).pushReplacementNamed(
                        '/admin',
                        arguments: widget.member,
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
            const Icon(Icons.person, color: Colors.lightBlueAccent, size: 20),
            const SizedBox(width: 8),
            const Text('USER PANEL'),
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
                  const Icon(Icons.person, color: Colors.lightBlueAccent, size: 24),
                  const SizedBox(width: 8),
                  const Text('USER PANEL'),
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
                  const Icon(Icons.person, color: Colors.lightBlueAccent, size: 28),
                  const SizedBox(width: 12),
                  const Text('USER PANEL'),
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
                        color: Colors.lightBlueAccent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.lightBlueAccent.withOpacity(0.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person,
                            size: 16,
                            color: Colors.lightBlueAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'ID: ${widget.member.id} (User)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.lightBlueAccent,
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
          color: Colors.lightBlueAccent.withOpacity(0.3),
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
          selectedItemColor: Colors.lightBlueAccent,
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
