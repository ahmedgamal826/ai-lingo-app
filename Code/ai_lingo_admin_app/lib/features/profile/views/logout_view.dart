import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/services/admin_auth_services.dart';
import 'package:ai_lingo_admin_app/features/auth/views/login_view.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/profile/widgets/profile_page_chrome.dart';
import 'package:flutter/material.dart';

/// Logout confirmation.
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
      body: ProfileBackdrop(
        child: Column(
          children: [
            const ProfileHeaderBar(title: 'Logout', showBack: true),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ProfileSurfaceCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: AppColors.errorLight,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.logout_rounded,
                            size: 24,
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 18),
                        CustomText(
                          text: 'Signing off, $_firstName?',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 10),
                        const CustomText(
                          text:
                              'You’re about to log out of your admin account.\nYour changes have been saved.',
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 22),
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
      ),
    );
  }
}
