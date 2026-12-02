import 'package:ai_lingo_admin_app/core/theme/app_colors.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_card.dart';
import 'package:ai_lingo_admin_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_admin_app/features/profile/services/admin_settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

/// Google Drive PDFs opened in the browser / Drive app.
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
            text: 'AI Lingo',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            maxLines: 1,
          ),
          const SizedBox(height: 4),
          const CustomText(
            text: 'Version 1.0.0',
            fontSize: 10,
            color: AppColors.textSecondary,
            maxLines: 1,
          ),
          const SizedBox(height: 12),
          const CustomText(
            text:
                'AI Lingo helps learners build language skills through guided practice and personalized learning. Practice vocabulary, improve your skills, and track your learning progress.',
            fontSize: 11,
            color: AppColors.textSecondary,
            textAlign: TextAlign.center,
            height: 1.5,
            maxLines: 8,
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

Future<void> _openPdf(BuildContext context, String url, String label) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.tryParse(url.trim());
  if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http')) {
    messenger.showSnackBar(SnackBar(content: Text('$label link is invalid.')));
    return;
  }
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened) {
    messenger.showSnackBar(
      SnackBar(content: Text('Could not open $label PDF.')),
    );
  }
}

class AdminSettingsView extends StatefulWidget {
  const AdminSettingsView({super.key});

  @override
  State<AdminSettingsView> createState() => _AdminSettingsViewState();
}

class _AdminSettingsViewState extends State<AdminSettingsView> {
  AdminSettings _settings = const AdminSettings();

  @override
  void initState() {
    super.initState();
    AdminSettingsService.instance.load().then((s) {
      if (mounted) setState(() => _settings = s);
    });
  }

  /// Switch moves right away; if saving fails it goes back and we tell the admin.
  Future<void> _change(AdminSettings next) async {
    final previous = _settings;
    setState(() => _settings = next);
    try {
      await AdminSettingsService.instance.save(next);
    } catch (_) {
      if (!mounted) return;
      setState(() => _settings = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save. Check your connection.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          const AuthAppBar(title: 'Settings'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CustomText(
                    text: 'Notifications',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _SwitchRow(
                          title: 'New complaints',
                          subtitle: 'Stay on top of what matters',
                          value: _settings.newComplaints,
                          onChanged: (v) =>
                              _change(_settings.copyWith(newComplaints: v)),
                        ),
                        const SizedBox(height: 16),
                        _SwitchRow(
                          title: 'User activity',
                          subtitle: 'Useful updates, right on time',
                          value: _settings.userActivity,
                          onChanged: (v) =>
                              _change(_settings.copyWith(userActivity: v)),
                        ),
                        const SizedBox(height: 16),
                        _SwitchRow(
                          title: 'System alerts',
                          subtitle: 'Important news from AI-Lingo',
                          value: _settings.systemAlerts,
                          onChanged: (v) =>
                              _change(_settings.copyWith(systemAlerts: v)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const CustomText(
                    text: 'General',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 12),
                  _Card(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: 'assets/icons/shield-check.svg',
                          title: 'Privacy & security',
                          onTap: () => _openPdf(
                            context,
                            LegalLinks.privacySecurity,
                            'Privacy & security',
                          ),
                        ),
                        const _Line(),
                        _LinkRow(
                          icon: 'assets/icons/file-text.svg',
                          title: 'Terms of Service',
                          onTap: () => _openPdf(
                            context,
                            LegalLinks.termsOfService,
                            'Terms of Service',
                          ),
                        ),
                        const _Line(),
                        _LinkRow(
                          icon: 'assets/icons/info.svg',
                          title: 'About AI-Lingo',
                          badge: 'v1.0.0',
                          onTap: () => _showAbout(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 48),
                  const Center(
                    child: CustomText(
                      text:
                          'Built for better conversations.\nYour preferences are saved automatically.',
                      fontSize: 10,
                      color: AppColors.textSecondary,
                      textAlign: TextAlign.center,
                      height: 1.4,
                    ),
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

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.padding});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: CustomCard(
      backgroundColor: AppColors.white,
      elevation: 0,
      borderRadius: BorderRadius.circular(18),
      padding: padding,
      child: child,
    ),
  );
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
        Switch(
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

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge,
  });

  final String icon;
  final String title;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SvgPicture.asset(
                icon,
                width: 16,
                height: 16,
                colorFilter: const ColorFilter.mode(
                  AppColors.primary,
                  BlendMode.srcIn,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomText(
                text: title,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                maxLines: 1,
              ),
            ),
            if (badge != null) ...[
              CustomStatusBadge(label: badge!, tone: CustomTone.info),
              const SizedBox(width: 8),
            ],
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
