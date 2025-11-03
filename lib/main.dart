import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'themes/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/admin_main_screen.dart';
import 'screens/user_main_screen.dart';
import 'models/member.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // กำหนดค่า image cache เพื่อป้องกัน buffer overflow
  PaintingBinding.instance.imageCache.maximumSize = 100; // จำกัดจำนวนรูปใน cache
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 << 20; // จำกัด 50MB
  
  // Initialize Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // ✅ Initialize Notification Service
  try {
    await NotificationService().initialize();
    print('✅ Notification Service initialized in main');
  } catch (e) {
    print('⚠️ Error initializing Notification Service: $e');
  }
  
  runApp(const LogisticsApp());
}

class LogisticsApp extends StatelessWidget {
  const LogisticsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Logistics Management',
      theme: AppTheme.theme(context), // ✅ ส่ง context เพื่อ responsive theme
      
      // ✅ เพิ่ม builder เพื่อควบคุม MediaQuery และ textScaleFactor
      builder: (context, child) {
        return MediaQuery(
          // ✅ จำกัด textScaleFactor ไม่ให้เกิน 1.3 (ป้องกัน UI แตก)
          data: MediaQuery.of(context).copyWith(
            textScaleFactor: MediaQuery.of(context).textScaleFactor.clamp(0.8, 1.3),
          ),
          child: child!,
        );
      },
      
      home: const SplashScreen(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/admin': (context) {
          // Get member from arguments
          final member = ModalRoute.of(context)?.settings.arguments as Member?;
          if (member != null) {
            return AdminMainScreen(member: member);
          }
          return const LoginScreen(); // Fallback if no member
        },
        '/user': (context) {
          // Get member from arguments
          final member = ModalRoute.of(context)?.settings.arguments as Member?;
          if (member != null) {
            return MainScreen(member: member);
          }
          return const LoginScreen(); // Fallback if no member
        },
      },
      debugShowCheckedModeBanner: false,
    );
  }
}
