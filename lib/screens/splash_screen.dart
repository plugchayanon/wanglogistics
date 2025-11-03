import 'package:flutter/material.dart';
import '../widgets/common/glass_widgets.dart';
import '../services/auth_state_service.dart';
import 'auth/login_screen.dart';
import 'user_main_screen.dart';
import 'vehicle/vehicle_selection_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> 
    with SingleTickerProviderStateMixin {
  final AuthStateService _authStateService = AuthStateService();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _checkAuthState();
  }

  void _setupAnimations() {
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    ));

    _animationController.forward();
  }

  Future<void> _checkAuthState() async {
    // รอให้ animation เล่นสักครู่
    await Future.delayed(const Duration(milliseconds: 500));

    try {
      // ตรวจสอบว่าควรจะ auto login หรือไม่
      final shouldAutoLogin = await _authStateService.shouldAutoLogin();
      
      if (shouldAutoLogin) {
        // ตรวจสอบและรีเฟรชข้อมูลผู้ใช้
        final member = await _authStateService.validateAndRefreshUser();
        
        if (member != null && mounted) {
          // ตรวจสอบ role ของผู้ใช้
          if (member.isAdmin) {
            // Admin ไปหน้าหลักตรง ๆ
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => MainScreen(member: member),
              ),
            );
          } else {
            // User ไปหน้าเลือกรถและเส้นทางก่อน
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => VehicleSelectionScreen(member: member),
              ),
            );
          }
          return;
        }
      }
      
      // ถ้าไม่มีการล็อกอินหรือข้อมูลไม่ถูกต้อง ไปหน้า login
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const LoginScreen(),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error checking auth state: $e');
      
      // ถ้ามี error ให้ไปหน้า login
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const LoginScreen(),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BackgroundGradient(
        child: Center(
          child: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const LogoWidget(size: 120),
                      const SizedBox(height: 32),
                      Text(
                        'LOGISTICS',
                        style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: 4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'ระบบจัดการโลจิสติกส์',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 48),
                      const SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'กำลังเริ่มต้นระบบ...',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
