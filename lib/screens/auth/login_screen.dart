import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../widgets/common/glass_widgets.dart';
import '../../services/firebase_auth_service.dart';
import '../../services/auth_state_service.dart';
import '../../models/member.dart';
import 'register_screen.dart';
import '../vehicle/vehicle_selection_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = FirebaseAuthService();
  final _authStateService = AuthStateService();

  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final member = await _authService.login(
        _idController.text.trim(),
        _passwordController.text.trim(),
      );

      if (member != null) {
        // บันทึกสถานะการล็อกอิน
        await _authStateService.saveLoginState(member);

        if (mounted) {
          // ตรวจสอบ role ของผู้ใช้เพื่อไปหน้าที่เหมาะสม
          if (member.role == UserRole.user) {
            // ผู้ใช้ทั่วไปไปหน้าเลือกรถ
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => VehicleSelectionScreen(member: member),
              ),
            );
          } else {
            // Admin ไปหน้า AdminMainScreen โดยตรง
            Navigator.of(context).pushReplacementNamed('/admin', arguments: member);
          }
        }
      } else {
        _showErrorDialog('ID หรือรหัสผ่านไม่ถูกต้อง');
      }
    } catch (e) {
      _showErrorDialog(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.transparent,
        content: GlassContainer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.redAccent,
                size: 48,
              ),
              const SizedBox(height: 16),
              Text(
                'เกิดข้อผิดพลาด',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              GlassButton(
                text: 'ตกลง',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(child: _buildLoginForm()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabletLayout() {
    return SafeArea(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(32.0),
          child: _buildLoginForm(),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return SafeArea(
      child: Center(
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(48.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ยินดีต้อนรับสู่',
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                    Text(
                      'LOGISTICS',
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'ระบบจัดการโลจิสติกส์ที่ทันสมัย',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 500),
                padding: const EdgeInsets.all(48.0),
                child: _buildLoginForm(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _formKey,
      child: GlassContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LogoWidget(size: 80),
            const SizedBox(height: 24),
            Text(
              'LOGISTICS',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 8),
            Text('เข้าสู่ระบบ', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 32),
            GlassTextField(
              label: 'ID',
              hintText: 'กรุณากรอก ID ของคุณ',
              controller: _idController,
              keyboardType: TextInputType.number,
              prefixIcon: Icons.badge_outlined,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'กรุณากรอก ID';
                }
                if (value.length < 3) {
                  return 'ID ต้องมีอย่างน้อย 3 หลัก';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            GlassTextField(
              label: 'รหัสผ่าน',
              hintText: 'กรุณากรอกรหัสผ่าน',
              controller: _passwordController,
              obscureText: _obscurePassword,
              keyboardType: TextInputType.number,
              prefixIcon: Icons.lock_outline,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  color: Theme.of(context).iconTheme.color,
                ),
                onPressed: () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                },
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'กรุณากรอกรหัสผ่าน';
                }
                if (value.length < 6) {
                  return 'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
                }
                return null;
              },
            ),
            const SizedBox(height: 32),
            GlassButton(
              text: 'เข้าสู่ระบบ',
              onPressed: _isLoading ? null : _login,
              isLoading: _isLoading,
              icon: Icons.login,
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const RegisterScreen(),
                  ),
                );
              },
              child: Text(
                'ยังไม่มีบัญชี? สมัครสมาชิก',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
