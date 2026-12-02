import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/auth/services/auth_services.dart';
import 'package:ai_lingo_user_app/features/auth/views/login_view.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_card.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:ai_lingo_user_app/features/profile/views/edit_profile_view.dart';
import 'package:ai_lingo_user_app/features/profile/views/learning_preferences_view.dart';
import 'package:ai_lingo_user_app/features/profile/views/settings_view.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/current_level_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// "Profile" tab of the main shell (the bottom navigation belongs to the shell).
class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  AppUser? _user;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = await ProfileStorage.getUser();
    if (mounted) setState(() => _user = user);
  }

  /// Opens [page] and refreshes the header when we come back.
  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await AuthService.instance.signOut();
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
    final user = _user;
    final name = (user?.name.isNotEmpty ?? false) ? user!.name : 'Learner';

    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const CustomText(
                text: 'Profile',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                maxLines: 1,
              ),
              const SizedBox(height: 24),

              // ---------------- Profile identity ----------------
              SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    ProfileAvatar(initials: profileInitials(name), size: 56),
                    const SizedBox(height: 9),
                    CustomText(
                      text: name,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 9),
                    CustomText(
                      text: user?.email ?? '',
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      maxLines: 1,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 9),
                    const CurrentLevelChip(),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ---------------- Menu card ----------------
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.indicatorInactive),
                ),
                child: CustomCard(
                  backgroundColor: AppColors.white,
                  elevation: 0,
                  borderRadius: BorderRadius.circular(18),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      _MenuRow(
                        icon: 'assets/icons/Edit.svg',
                        title: 'Edit Profile',
                        subtitle: 'Your name, avatar and details',
                        onTap: () => _open(const EditProfileView()),
                      ),
                      const _Divider(),
                      _MenuRow(
                        icon: 'assets/icons/sliders-horizontal.svg',
                        title: 'Learning Preferences',
                        subtitle: 'Your level, goals and reminders',
                        onTap: () => _open(const LearningPreferencesView()),
                      ),
                      const _Divider(),
                      _MenuRow(
                        icon: 'assets/icons/settings-2.svg',
                        title: 'Settings',
                        subtitle: 'Notifications and privacy',
                        onTap: () => _open(const SettingsView()),
                      ),
                      const _Divider(),
                      _MenuRow(
                        icon: 'assets/icons/life-buoy.svg',
                        title: 'Complaints & Support',
                        subtitle: 'We’re here to help you learn',
                        onTap: () =>
                            Navigator.pushNamed(context, '/profile/complaints'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // ---------------- Logout ----------------
              CustomRedButton(
                text: 'Logout',
                onTap: _logout,
                isLoading: _loggingOut,
              ),
              const SizedBox(height: 16),
              const Center(
                child: CustomText(
                  text: 'AI-Lingo · Version 1.0.0',
                  fontSize: 10,
                  color: AppColors.textSecondary,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Alex Carter" -> "AC"
String profileInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
  if (parts.isEmpty) return '?';
  return parts.take(2).map((e) => e[0].toUpperCase()).join();
}

/// Round avatar with the user's initials (also used by Edit Profile).
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.initials, this.size = 56});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.primarySoft,
        shape: BoxShape.circle,
      ),
      child: CustomText(
        text: initials,
        fontSize: size * 0.32,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
        maxLines: 1,
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    thickness: 1,
    color: AppColors.indicatorInactive,
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SvgPicture.asset(
                icon,
                width: 20,
                height: 20,
                colorFilter: const ColorFilter.mode(
                  AppColors.primary,
                  BlendMode.srcIn,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: title,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 4),
                  CustomText(
                    text: subtitle,
                    fontSize: 10,
                    color: AppColors.textSecondary,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
