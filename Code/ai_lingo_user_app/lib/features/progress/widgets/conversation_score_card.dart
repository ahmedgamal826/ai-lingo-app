import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../widgets_core/custom_card.dart';

class ConversationScoreCard extends StatelessWidget {
  const ConversationScoreCard({
    super.key,
    this.overallScore,
    this.grammarScore,
    this.vocabularyScore,
    this.conversationScore,
    this.isLoading = false,
  });

  final int? overallScore;
  final int? grammarScore;
  final int? vocabularyScore;
  final int? conversationScore;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final overallLabel =
        isLoading ? '--' : (overallScore == null ? '--' : '$overallScore%');
    final progressValue = (isLoading || overallScore == null)
        ? 0.0
        : (overallScore! / 100).clamp(0.0, 1.0);

    return CustomCard(
      backgroundColor: AppColors.white,
      elevation: 0,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Average conversation score',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                overallLabel,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
            child: LinearProgressIndicator(
              value: progressValue,
              minHeight: 5,
              backgroundColor: AppColors.indicatorInactive,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isLoading
                ? 'Grammar -- · Vocabulary -- · Conversation --'
                : 'Grammar ${_scoreOrDash(grammarScore)} · '
                    'Vocabulary ${_scoreOrDash(vocabularyScore)} · '
                    'Conversation ${_scoreOrDash(conversationScore)}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  static String _scoreOrDash(int? score) => score == null ? '--' : '$score';
}
