import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/services/admin_auth_services.dart';
import 'package:ai_lingo_admin_app/features/auth/views/login_view.dart';
import 'package:ai_lingo_admin_app/features/shell/views/main_shell_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Restores a persisted Firebase session on cold start.
///
/// Opens [MainShellView] when the signed-in user is still a valid admin,
/// otherwise [LoginScreen].
class AdminAuthGate extends StatefulWidget {
  const AdminAuthGate({super.key});

  @override
  State<AdminAuthGate> createState() => _AdminAuthGateState();
}

class _AdminAuthGateState extends State<AdminAuthGate> {
  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    // Wait until Firebase finishes restoring any local session.
    await FirebaseAuth.instance.authStateChanges().first;

    final isAdmin = await AdminAuthService.instance.isCurrentUserAdmin();
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            isAdmin ? const MainShellView() : const LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFF8F9FC),
      body: Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }
}
