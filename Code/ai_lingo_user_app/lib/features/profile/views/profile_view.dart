import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/core/theme/app_dimensions.dart';
import 'package:ai_lingo_user_app/core/theme/app_text_styles.dart';
import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/auth/services/auth_services.dart';
import 'package:ai_lingo_user_app/features/auth/views/login_view.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:ai_lingo_user_app/features/profile/views/edit_profile_view.dart';
import 'package:ai_lingo_user_app/features/profile/views/learning_preferences_view.dart';
import 'package:ai_lingo_user_app/features/profile/views/settings_view.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/current_level_chip.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/profile_components.dart';
import 'package:flutter/material.dart';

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
    final email = user?.email ?? '';

    return Scaffold(
      backgroundColor: kProfilePageBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Profile', style: AppTextStyles.appBarTitle),
                  ),
                  IconButton(
                    tooltip: 'Notifications',
                    onPressed: () =>
                        Navigator.pushNamed(context, '/profile/notifications'),
                    icon: const SvgAssetIcon(
                      'bell',
                      size: AppDimensions.iconMd,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Identity card
              ProfileCard(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      ProfileAvatar(initials: profileInitials(name), size: 72),
                      const SizedBox(height: 14),
                      Text(
                        name,
                        style: AppTextStyles.greeting.copyWith(fontSize: 20),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (email.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          email,
                          style: AppTextStyles.bodySecondary,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 12),
                      const CurrentLevelChip(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Menu card
              ProfileCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(
                  children: [
                    MenuTile(
                      assetPath: 'assets/icons/Edit.svg',
                      title: 'Edit Profile',
                      subtitle: 'Your name, avatar and details',
                      onTap: () => _open(const EditProfileView()),
                    ),
                    const _MenuDivider(),
                    MenuTile(
                      assetPath: 'assets/icons/sliders-horizontal.svg',
                      title: 'Learning Preferences',
                      subtitle: 'Your level, goals and reminders',
                      onTap: () => _open(const LearningPreferencesView()),
                    ),
                    const _MenuDivider(),
                    MenuTile(
                      assetPath: 'assets/icons/settings-2.svg',
                      title: 'Settings',
                      subtitle: 'Notifications and privacy',
                      onTap: () => _open(const SettingsView()),
                    ),
                    const _MenuDivider(),
                    MenuTile(
                      assetPath: 'assets/icons/life-buoy.svg',
                      title: 'Complaints & Support',
                      subtitle: 'We’re here to help you learn',
                      onTap: () =>
                          Navigator.pushNamed(context, '/profile/complaints'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              CustomRedButton(
                text: 'Logout',
                onTap: _logout,
                isLoading: _loggingOut,
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'AI-Lingo · Version 1.0.0',
                  style: AppTextStyles.meta,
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
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.primaryLight, width: 3),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: size * 0.30,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
          fontFamily: AppTextStyles.fontFamily,
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) => const Divider(
        height: 1,
        thickness: 1,
        color: AppColors.indicatorInactive,
      );
}
