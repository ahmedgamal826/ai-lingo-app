import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';

/// Matches Practice [CustomSegmentedTabs] sizing (height 44, radius 14).
class VocabularyFilterTabs extends StatelessWidget {
  const VocabularyFilterTabs({
    super.key,
    required this.selectedFilter,
    required this.favoriteCount,
    required this.allWordsCount,
    required this.onChanged,
  });

  final int selectedFilter;
  final int favoriteCount;
  final int allWordsCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppDimensions.segmentedHeight,
      padding: const EdgeInsets.all(AppDimensions.spaceXs),
      decoration: BoxDecoration(
        color: AppColors.indicatorInactive,
        borderRadius: BorderRadius.circular(AppDimensions.radiusButton),
      ),
      child: Row(
        children: [
          Expanded(child: _tab('All words · $allWordsCount', 0)),
          const SizedBox(width: AppDimensions.spaceXs),
          Expanded(child: _tab('Favorites · $favoriteCount', 1)),
        ],
      ),
    );
  }

  Widget _tab(String label, int index) {
    final selected = selectedFilter == index;
    return Material(
      color: selected ? AppColors.white : AppColors.indicatorInactive,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => onChanged(index),
        borderRadius: BorderRadius.circular(10),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: selected
                ? AppTextStyles.tabLabelActive
                : AppTextStyles.tabLabel,
          ),
        ),
      ),
    );
  }
}
