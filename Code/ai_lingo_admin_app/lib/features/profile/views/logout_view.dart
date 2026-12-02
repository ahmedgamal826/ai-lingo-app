import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/services/admin_auth_services.dart';
import 'package:ai_lingo_admin_app/features/auth/views/login_view.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:flutter/material.dart';

/// Logout confirmation. [name] is the admin's name ("Jamie Morgan").
class AdminLogoutView extends StatefulWidget {
  const AdminLogoutView({super.key, required this.name});

  final String name;

  @override
  State<AdminLogoutView> createState() => _AdminLogoutViewState();
}

class _AdminLogoutViewState extends State<AdminLogoutView> {
  bool _loggingOut = false;

  String get _firstName {
    final parts = widget.name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'there' : parts.first;
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await AdminAuthService.instance.signOut();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          const AuthAppBar(title: 'Logout'),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          size: 22,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      CustomText(
                        text: 'Signing off, $_firstName?',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      const CustomText(
                        text:
                            'You’re about to log out of your admin account.\nYour changes have been saved.',
                        fontSize: 11,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                      const SizedBox(height: 16),
                      CustomRedButton(
                        text: 'Logout',
                        onTap: _logout,
                        isLoading: _loggingOut,
                      ),
                      const SizedBox(height: 12),
                      CustomDarkButton(
                        text: 'Stay in My Workspace',
                        onTap: () => Navigator.maybePop(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
