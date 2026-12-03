import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../widgets_core/custom_card.dart';

class WeeklyActivityCard extends StatelessWidget {
  const WeeklyActivityCard({
    super.key,
    required this.weekRangeLabel,
    required this.dailyMinutes,
    required this.weeklyTotalMinutes,
    this.percentChange,
    this.isLoading = false,
  });

  final String weekRangeLabel;
  final List<int> dailyMinutes;
  final int weeklyTotalMinutes;
  final int? percentChange;
  final bool isLoading;

  static const _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final values = List<int>.from(
      dailyMinutes.length == 7 ? dailyMinutes : List<int>.filled(7, 0),
    );
    final maxValue = values.fold<int>(0, (m, v) => v > m ? v : m);
    final todayIndex = DateTime.now().weekday - DateTime.monday; // 0..6

    return CustomCard(
      backgroundColor: AppColors.white,
      elevation: 0,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Weekly activity',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                isLoading ? '--' : weekRangeLabel,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                isLoading ? '-- min' : '$weeklyTotalMinutes min',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (!isLoading && percentChange != null) ...[
                const SizedBox(width: 7),
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        percentChange! >= 0
                            ? Icons.arrow_upward
                            : Icons.arrow_downward,
                        size: 10,
                        color: percentChange! >= 0
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${percentChange!.abs()}% from last week',
                        style: TextStyle(
                          color: percentChange! >= 0
                              ? AppColors.success
                              : AppColors.danger,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 91,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (index) {
                final minutes = values[index];
                final barHeight = maxValue <= 0
                    ? 4.0
                    : (4.0 + (minutes / maxValue) * 62.0).clamp(4.0, 66.0);
                final active = index == todayIndex;
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        height: isLoading ? 12 : barHeight,
                        width: 15,
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primary
                              : AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _labels[index],
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
