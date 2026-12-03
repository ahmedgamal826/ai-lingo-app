import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/core/theme/app_dimensions.dart';
import 'package:ai_lingo_user_app/core/theme/app_text_styles.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/custom_button.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Privacy / Terms screen that works even when native plugin channels are down.
class LegalDocumentView extends StatelessWidget {
  const LegalDocumentView({
    super.key,
    required this.title,
    required this.url,
  });

  final String title;
  final String url;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link copied. Paste it in Chrome.')),
    );
  }

  Future<void> _openBrowser(BuildContext context) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication) ||
          await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (ok || !context.mounted) return;
    } catch (_) {}

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Browser plugin not ready. Use Copy link, or stop the app and run flutter run again.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ProfilePage(
      title: title,
      child: ProfileBody(
        child: ProfileCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius:
                      BorderRadius.circular(AppDimensions.radiusMd),
                ),
                child: const Icon(
                  Icons.description_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: AppTextStyles.greeting.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                'Read this document in your browser. If Open fails on this build, copy the link and paste it in Chrome.',
                style: AppTextStyles.bodySecondary.copyWith(height: 1.45),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius:
                      BorderRadius.circular(AppDimensions.radiusMd),
                ),
                child: Text(
                  url,
                  style: AppTextStyles.meta.copyWith(
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              CustomDarkButton(
                width: double.infinity,
                text: 'Open in browser',
                onTap: () => _openBrowser(context),
              ),
              const SizedBox(height: 12),
              CustomLightButton(
                width: double.infinity,
                text: 'Copy link',
                onTap: () => _copy(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
