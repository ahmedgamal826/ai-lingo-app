import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/profile/services/admin_settings_service.dart';
import 'package:ai_lingo_admin_app/features/profile/views/legal_document_view.dart';
import 'package:ai_lingo_admin_app/features/profile/widgets/profile_page_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class LegalLinks {
  static const String privacySecurity =
      'https://drive.google.com/file/d/1uH1yZxxpKFew27hiSlz5Sc3_Akg3OEtO/view?usp=sharing';
  static const String termsOfService =
      'https://drive.google.com/file/d/1vgesJ0Q0U4aCh9lPKXPLQK9_Ehn7eyRV/view?usp=sharing';
}

void _showAbout(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: SvgPicture.asset(
              'assets/icons/info.svg',
              width: 25,
              height: 25,
              colorFilter: const ColorFilter.mode(
                AppColors.primary,
                BlendMode.srcIn,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const CustomText(
            text: 'AI-Lingo',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            maxLines: 1,
          ),
          const SizedBox(height: 4),
          const CustomText(
            text: 'Version 1.0.0',
            fontSize: 11,
            color: AppColors.textSecondary,
            maxLines: 1,
          ),
          const SizedBox(height: 12),
          const CustomText(
            text:
                'AI-Lingo helps learners build language skills through guided practice and personalized learning.',
            fontSize: 12,
            color: AppColors.textSecondary,
            textAlign: TextAlign.center,
            height: 1.5,
            maxLines: 6,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const CustomText(
            text: 'Close',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      ],
    ),
  );
}

void _openPdf(BuildContext context, String url, String label) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LegalDocumentView(title: label, url: url),
    ),
  );
}

class AdminSettingsView extends StatefulWidget {
  const AdminSettingsView({super.key});

  @override
  State<AdminSettingsView> createState() => _AdminSettingsViewState();
}

class _AdminSettingsViewState extends State<AdminSettingsView> {
  AdminSettings _settings = const AdminSettings();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    AdminSettingsService.instance.load().then((s) {
      if (!mounted) return;
      setState(() {
        _settings = s;
        _loading = false;
      });
    });
  }

  Future<void> _change(AdminSettings next) async {
    setState(() => _settings = next);
    // Service never throws; keeps value in memory even if prefs/Firestore fail.
    await AdminSettingsService.instance.save(next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ProfileBackdrop(
        child: Column(
          children: [
            const ProfileHeaderBar(title: 'Settings', showBack: true),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ProfileSectionLabel('Notifications'),
                          const SizedBox(height: 12),
                          ProfileSurfaceCard(
                            child: Column(
                              children: [
                                _SwitchRow(
                                  title: 'New complaints',
                                  subtitle: 'Stay on top of what matters',
                                  value: _settings.newComplaints,
                                  onChanged: (v) => _change(
                                    _settings.copyWith(newComplaints: v),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _SwitchRow(
                                  title: 'User activity',
                                  subtitle: 'Useful updates, right on time',
                                  value: _settings.userActivity,
                                  onChanged: (v) => _change(
                                    _settings.copyWith(userActivity: v),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _SwitchRow(
                                  title: 'System alerts',
                                  subtitle: 'Important news from AI-Lingo',
                                  value: _settings.systemAlerts,
                                  onChanged: (v) => _change(
                                    _settings.copyWith(systemAlerts: v),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          const ProfileSectionLabel('General'),
                          const SizedBox(height: 12),
                          ProfileSurfaceCard(
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                            child: Column(
                              children: [
                                ProfileMenuTile(
                                  icon: 'assets/icons/shield-check.svg',
                                  title: 'Privacy & security',
                                  subtitle: 'How we protect your workspace',
                                  onTap: () => _openPdf(
                                    context,
                                    LegalLinks.privacySecurity,
                                    'Privacy & security',
                                  ),
                                ),
                                ProfileMenuTile(
                                  icon: 'assets/icons/file-text.svg',
                                  title: 'Terms of Service',
                                  subtitle: 'Rules for using AI-Lingo',
                                  onTap: () => _openPdf(
                                    context,
                                    LegalLinks.termsOfService,
                                    'Terms of Service',
                                  ),
                                ),
                                ProfileMenuTile(
                                  icon: 'assets/icons/info.svg',
                                  title: 'About AI-Lingo',
                                  subtitle: 'Version v1.0.0',
                                  onTap: () => _showAbout(context),
                                  showDivider: false,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 36),
                          const Center(
                            child: CustomText(
                              text:
                                  'Built for better conversations.\nYour preferences are saved automatically.',
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              textAlign: TextAlign.center,
                              height: 1.45,
                              maxLines: 2,
                            ),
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

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText(
                text: title,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                maxLines: 1,
              ),
              const SizedBox(height: 4),
              CustomText(
                text: subtitle,
                fontSize: 11,
                color: AppColors.textSecondary,
                maxLines: 2,
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeThumbColor: AppColors.white,
          activeTrackColor: AppColors.primary,
          inactiveThumbColor: AppColors.white,
          inactiveTrackColor: AppColors.indicatorInactive,
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ],
    );
  }
}
