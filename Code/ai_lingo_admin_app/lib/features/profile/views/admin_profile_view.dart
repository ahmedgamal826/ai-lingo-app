import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_card.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/profile/services/admin_profile_service.dart';

import 'package:ai_lingo_admin_app/features/profile/views/change_password_view.dart';
import 'package:ai_lingo_admin_app/features/profile/views/edit_profile_view.dart';
import 'package:ai_lingo_admin_app/features/profile/views/logout_view.dart';
import 'package:ai_lingo_admin_app/features/profile/views/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// "Profile" tab of the admin shell (the bottom navigation belongs to the shell).
class AdminProfileView extends StatefulWidget {
  const AdminProfileView({super.key});

  @override
  State<AdminProfileView> createState() => _AdminProfileViewState();
}

class _AdminProfileViewState extends State<AdminProfileView> {
  AdminProfile? _profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await AdminProfileService.instance.load();
      if (mounted) setState(() => _profile = p);
    } catch (_) {
      // keep the placeholders; the user can come back and retry
    }
  }

  Future<void> _editProfile() async {
    final p = _profile;
    if (p == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminEditProfileView(profile: p)),
    );
    _load();
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          // White header with the page title
          Container(
            width: double.infinity,
            color: AppColors.white,
            child: const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: CustomText(
                  text: 'Profile',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  maxLines: 1,
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              child: Column(
                children: [
                  AdminAvatar(initials: p?.initials ?? '', size: 56),
                  const SizedBox(height: 12),
                  CustomText(
                    text: p?.name ?? '',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  CustomText(
                    text: p?.email ?? '',
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  const AdminRoleBadge(),
                  const SizedBox(height: 24),

                  // ---------------- Menu card ----------------
                  SizedBox(
                    width: double.infinity,
                    child: CustomCard(
                      backgroundColor: AppColors.white,
                      elevation: 0,
                      borderRadius: BorderRadius.circular(18),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Column(
                        children: [
                          _MenuRow(
                            icon: 'assets/icons/Edit.svg',
                            title: 'Edit Profile',
                            subtitle: 'Your name, avatar and details',
                            onTap: _editProfile,
                          ),
                          const _Line(),
                          _MenuRow(
                            icon: 'assets/icons/sliders-horizontal.svg',
                            title: 'Settings',
                            subtitle: 'Notifications and privacy',
                            onTap: () => _push(const AdminSettingsView()),
                          ),
                          const _Line(),
                          _MenuRow(
                            icon: 'assets/icons/key-round.svg',
                            title: 'Change Password',
                            subtitle: 'Keep your account secure',
                            onTap: () => _push(const AdminChangePasswordView()),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 56),

                  CustomRedButton(
                    text: 'Logout',
                    onTap: () => _push(AdminLogoutView(name: p?.name ?? '')),
                  ),
                  const SizedBox(height: 16),
                  const CustomText(
                    text: 'AI-Lingo · Version 1.0.0',
                    fontSize: 10,
                    color: AppColors.textSecondary,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Purple initials avatar (shared with the edit page).
class AdminAvatar extends StatelessWidget {
  const AdminAvatar({super.key, required this.initials, this.size = 56});
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.purpleLight,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: 2),
      ),
      child: CustomText(
        text: initials,
        fontSize: size * 0.32,
        fontWeight: FontWeight.w700,
        color: AppColors.purple,
        maxLines: 1,
      ),
    );
  }
}

/// "Administrator" pill.
class AdminRoleBadge extends StatelessWidget {
  const AdminRoleBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.purpleLight,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const CustomText(
        text: AdminProfile.role,
        fontSize: 9,
        fontWeight: FontWeight.w600,
        color: AppColors.purple,
        maxLines: 1,
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();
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
