import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_text.dart';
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
    return Scaffold(
      backgroundColor: AppColors.primaryLight,
      body: Column(
        children: [
          AuthAppBar(title: title),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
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
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.description_outlined,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomText(
                      text: title,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    const CustomText(
                      text:
                          'Read this document in your browser. If Open fails on this build, copy the link and paste it in Chrome.',
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.45,
                      maxLines: 4,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: CustomText(
                        text: url,
                        fontSize: 11,
                        color: AppColors.textPrimary,
                        maxLines: 4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    CustomDarkButton(
                      text: 'Open in browser',
                      onTap: () => _openBrowser(context),
                    ),
                    const SizedBox(height: 12),
                    CustomLightButton(
                      text: 'Copy link',
                      onTap: () => _copy(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
