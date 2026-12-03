import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/core/theme/app_dimensions.dart';
import 'package:ai_lingo_user_app/core/theme/app_text_styles.dart';
import 'package:ai_lingo_user_app/features/profile/services/settings_storage.dart';
import 'package:ai_lingo_user_app/features/profile/views/legal_document_view.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/custom_card.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            ),
            child: SvgPicture.asset(
              'assets/icons/info.svg',
              width: 26,
              height: 26,
              colorFilter: const ColorFilter.mode(
                AppColors.primary,
                BlendMode.srcIn,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'AI Lingo',
            style: AppTextStyles.greeting.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text('Version 1.0.0', style: AppTextStyles.meta),
          const SizedBox(height: 12),
          Text(
            'AI Lingo helps learners build language skills through guided practice and personalized learning. Practice vocabulary, improve your skills, and track your learning progress.',
            style: AppTextStyles.bodySecondary.copyWith(height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            'Close',
            style: AppTextStyles.link.copyWith(fontWeight: FontWeight.w600),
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

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  AppSettings _settings = const AppSettings();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    SettingsStorage.load().then((s) {
      if (mounted) {
        setState(() {
          _settings = s;
          _loading = false;
        });
      }
    });
  }

  /// Updates the switch right away, then saves to Firestore.
  /// If saving fails the switch goes back and the user is told.
  Future<void> _change(AppSettings next) async {
    final previous = _settings;
    setState(() => _settings = next);
    try {
      await SettingsStorage.save(next);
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
    return ProfilePage(
      title: 'Settings',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ProfileBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionTitle('Notifications'),
                  const SizedBox(height: AppDimensions.spaceMd),
                  ProfileCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _SwitchRow(
                          title: 'Practice reminders',
                          subtitle: 'Stay on top of what matters',
                          value: _settings.practiceReminders,
                          onChanged: (v) => _change(
                            _settings.copyWith(practiceReminders: v),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _SwitchRow(
                          title: 'Weekly test updates',
                          subtitle: 'Useful updates, right on time',
                          value: _settings.weeklyUpdates,
                          onChanged: (v) =>
                              _change(_settings.copyWith(weeklyUpdates: v)),
                        ),
                        const SizedBox(height: 16),
                        _SwitchRow(
                          title: 'Announcements',
                          subtitle: 'Important news from AI-Lingo',
                          value: _settings.announcements,
                          onChanged: (v) =>
                              _change(_settings.copyWith(announcements: v)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimensions.spaceXl),
                  const SectionTitle('General'),
                  const SizedBox(height: AppDimensions.spaceMd),
                  ProfileCard(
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
                        const Divider(
                          height: 1,
                          color: AppColors.indicatorInactive,
                        ),
                        _LinkRow(
                          icon: 'assets/icons/file-text.svg',
                          title: 'Terms of Service',
                          onTap: () => _openPdf(
                            context,
                            LegalLinks.termsOfService,
                            'Terms of Service',
                          ),
                        ),
                        const Divider(
                          height: 1,
                          color: AppColors.indicatorInactive,
                        ),
                        _LinkRow(
                          icon: 'assets/icons/info.svg',
                          title: 'About AI-Lingo',
                          badge: 'v1.0.0',
                          onTap: () => _showAbout(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  Center(
                    child: Text(
                      'Built for better conversations.\nYour preferences are saved automatically.',
                      style: AppTextStyles.meta.copyWith(height: 1.45),
                      textAlign: TextAlign.center,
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
              Text(
                title,
                style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 3),
              Text(subtitle, style: AppTextStyles.meta),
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
      borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
              ),
              child: SvgPicture.asset(
                icon,
                width: 17,
                height: 17,
                colorFilter: const ColorFilter.mode(
                  AppColors.primary,
                  BlendMode.srcIn,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (badge != null) ...[
              CustomStatusBadge(label: badge!, tone: CustomTone.info),
              const SizedBox(width: 8),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
