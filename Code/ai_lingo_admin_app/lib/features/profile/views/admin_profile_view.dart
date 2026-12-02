import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/profile/services/admin_profile_service.dart';
import 'package:ai_lingo_admin_app/features/profile/views/change_password_view.dart';
import 'package:ai_lingo_admin_app/features/profile/views/edit_profile_view.dart';
import 'package:ai_lingo_admin_app/features/profile/views/logout_view.dart';
import 'package:ai_lingo_admin_app/features/profile/views/settings_view.dart';
import 'package:ai_lingo_admin_app/features/profile/widgets/profile_page_chrome.dart';
import 'package:flutter/material.dart';

export 'package:ai_lingo_admin_app/features/profile/widgets/profile_page_chrome.dart'
    show AdminAvatar, AdminRoleBadge;

/// Profile tab of the admin shell.
class AdminProfileView extends StatefulWidget {
  const AdminProfileView({super.key});

  @override
  State<AdminProfileView> createState() => _AdminProfileViewState();
}

class _AdminProfileViewState extends State<AdminProfileView> {
  AdminProfile? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await AdminProfileService.instance.load();
      if (mounted) setState(() => _profile = p);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editProfile() async {
    final p = _profile;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile is still loading. Try again.')),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminEditProfileView(profile: p)),
    );
    if (mounted) _load();
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      body: ProfileBackdrop(
        child: Column(
          children: [
            const ProfileHeaderBar(title: 'Profile'),
            Expanded(
              child: _loading && p == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      child: Column(
                        children: [
                          ProfileHeroBanner(
                            child: Column(
                              children: [
                                AdminAvatar(
                                  initials: p?.initials ?? 'A',
                                  size: 78,
                                ),
                                const SizedBox(height: 14),
                                CustomText(
                                  text: p?.name.isNotEmpty == true
                                      ? p!.name
                                      : 'Admin',
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                CustomText(
                                  text: p?.email ?? '',
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 12),
                                const AdminRoleBadge(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          ProfileSurfaceCard(
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                            child: Column(
                              children: [
                                ProfileMenuTile(
                                  icon: 'assets/icons/Edit.svg',
                                  title: 'Edit Profile',
                                  subtitle: 'Your name, avatar and details',
                                  onTap: _editProfile,
                                ),
                                ProfileMenuTile(
                                  icon: 'assets/icons/sliders-horizontal.svg',
                                  title: 'Settings',
                                  subtitle: 'Notifications and privacy',
                                  onTap: () =>
                                      _push(const AdminSettingsView()),
                                ),
                                ProfileMenuTile(
                                  icon: 'assets/icons/key-round.svg',
                                  title: 'Change Password',
                                  subtitle: 'Keep your account secure',
                                  onTap: () =>
                                      _push(const AdminChangePasswordView()),
                                  showDivider: false,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                          CustomRedButton(
                            text: 'Logout',
                            onTap: () => _push(
                              AdminLogoutView(name: p?.name ?? 'Admin'),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const CustomText(
                            text: 'AI-Lingo · Version 1.0.0',
                            fontSize: 11,
                            color: AppColors.textSecondary,
                            maxLines: 1,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
