import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../core/widgets/custom_card.dart';
import '../core/widgets/custom_text.dart';
import '../models/home_models.dart';
import 'home_scale.dart';

class SavedWordPreviewCard extends StatelessWidget {
  const SavedWordPreviewCard({
    super.key,
    required this.preview,
    this.onPlayTap,
    this.onCardTap,
    this.isSpeaking = false,
  });

  final SavedWordPreview preview;
  final VoidCallback? onPlayTap;
  final VoidCallback? onCardTap;
  final bool isSpeaking;

  @override
  Widget build(BuildContext context) {
    final radius = homeScale(context, AppDimensions.radiusLg);
    final padding = homeScale(context, AppDimensions.cardPaddingSm);
    final bookmarkSize = homeScale(context, AppDimensions.icon22);
    final volumeSize = homeScale(context, AppDimensions.icon18);

    return CustomCard(
      elevation: AppDimensions.elevationNone,
      backgroundColor: AppColors.white,
      borderRadius: BorderRadius.circular(radius),
      padding: EdgeInsets.all(padding),
      child: InkWell(
        onTap: preview.isEmpty ? null : onCardTap,
        borderRadius: BorderRadius.circular(radius),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SvgPicture.asset(
              AppAssets.bookmark,
              width: bookmarkSize,
              height: bookmarkSize,
              colorFilter: preview.isEmpty
                  ? const ColorFilter.mode(
                      AppColors.textSecondary,
                      BlendMode.srcIn,
                    )
                  : null,
            ),
            SizedBox(width: homeScale(context, AppDimensions.spaceMd)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    preview.word,
                    style: AppTextStyles.wordTitle.copyWith(
                      fontSize: homeScale(
                        context,
                        AppTextStyles.wordTitle.fontSize!,
                      ),
                    ),
                    maxLines: 1,
                  ),
                  SizedBox(height: homeScale(context, 2)),
                  CustomText(
                    preview.definition,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: homeScale(
                        context,
                        AppTextStyles.caption.fontSize!,
                      ),
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            SizedBox(width: homeScale(context, AppDimensions.spaceSm)),
            if (!preview.isEmpty)
              GestureDetector(
                onTap: onPlayTap,
                child: isSpeaking
                    ? SizedBox(
                        width: volumeSize,
                        height: volumeSize,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : SvgPicture.asset(
                        AppAssets.volume2,
                        width: volumeSize,
                        height: volumeSize,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
