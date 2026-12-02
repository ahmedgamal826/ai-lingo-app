import 'package:flutter/material.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../core/widgets/custom_button.dart';
import '../core/widgets/custom_text.dart';

/// Modern confirmation dialog for leaving an unfinished practice conversation.
class LeaveConversationDialog extends StatefulWidget {
  const LeaveConversationDialog({
    super.key,
    required this.progressSaved,
    this.onLeave,
  });

  /// When true, show the reassuring "progress is saved" panel.
  final bool progressSaved;

  /// Optional async work before confirming leave (e.g. flush pending writes).
  final Future<void> Function()? onLeave;

  static Future<bool?> show(
    BuildContext context, {
    required bool progressSaved,
    Future<void> Function()? onLeave,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => LeaveConversationDialog(
        progressSaved: progressSaved,
        onLeave: onLeave,
      ),
    );
  }

  @override
  State<LeaveConversationDialog> createState() =>
      _LeaveConversationDialogState();
}

class _LeaveConversationDialogState extends State<LeaveConversationDialog> {
  bool _leaving = false;

  Future<void> _handleLeave() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    try {
      await widget.onLeave?.call();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _leaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    // ~85–90% width on phones, capped for tablets/large screens.
    final dialogWidth = (screenWidth * 0.88).clamp(280.0, 400.0);

    return Dialog(
      backgroundColor: AppColors.white,
      elevation: AppDimensions.elevationMd,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      alignment: Alignment.center,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDimensions.radiusXl), // 24
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: dialogWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.paddingLg,
            AppDimensions.paddingLg,
            AppDimensions.paddingLg,
            AppDimensions.paddingMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.warningLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.warning,
                  size: AppDimensions.iconMd,
                ),
              ),
              const SizedBox(height: AppDimensions.spaceLg),
              CustomText(
                AppStrings.conversationLeaveTitle,
                style: AppTextStyles.sectionTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.spaceSm),
              CustomText(
                AppStrings.conversationLeaveSubtitle,
                style: AppTextStyles.bodySecondary,
                textAlign: TextAlign.center,
                maxLines: 3,
              ),
              const SizedBox(height: AppDimensions.spaceLg),
              _ProgressInfoPanel(progressSaved: widget.progressSaved),
              const SizedBox(height: AppDimensions.spaceXl),
              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      title: AppStrings.quizStay,
                      height: AppDimensions.buttonHeightSm,
                      backgroundColor: AppColors.primaryLight,
                      foregroundColor: AppColors.primary,
                      isEnabled: !_leaving,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: AppDimensions.spaceMd),
                  Expanded(
                    child: CustomButton(
                      title: AppStrings.quizLeave,
                      height: AppDimensions.buttonHeightSm,
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      isLoading: _leaving,
                      onPressed: _handleLeave,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressInfoPanel extends StatelessWidget {
  const _ProgressInfoPanel({required this.progressSaved});

  final bool progressSaved;

  @override
  Widget build(BuildContext context) {
    final title = progressSaved
        ? AppStrings.conversationLeaveProgressTitle
        : AppStrings.conversationLeaveProgressWarningTitle;
    final body = progressSaved
        ? AppStrings.conversationLeaveProgressBody
        : AppStrings.conversationLeaveProgressWarningBody;
    final icon = progressSaved
        ? Icons.info_outline_rounded
        : Icons.warning_amber_rounded;
    final iconColor =
        progressSaved ? AppColors.warning : AppColors.danger;
    final background =
        progressSaved ? AppColors.warningLight : AppColors.errorLight;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.paddingMd),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppDimensions.iconSm, color: iconColor),
          const SizedBox(width: AppDimensions.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  title,
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                  maxLines: 2,
                ),
                const SizedBox(height: AppDimensions.spaceXs),
                CustomText(
                  body,
                  style: AppTextStyles.bodySecondary,
                  maxLines: 5,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
