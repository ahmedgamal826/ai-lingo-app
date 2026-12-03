import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../vocabulary/views/vocabulary_view.dart';
import '../viewmodels/progress_cubit.dart';
import '../viewmodels/progress_state.dart';
import '../widgets_core/custom_bottom_nav_bar.dart';
import '../widgets/progress_streak_card.dart';
import '../widgets/weekly_activity_card.dart';
import '../widgets/progress_stat_card.dart';
import '../widgets/conversation_score_card.dart';
import '../widgets/progress_level_caption.dart';

/// Progress screen built with the project's existing shared widgets.
class ProgressView extends StatefulWidget {
  const ProgressView({
    super.key,
    this.showBottomNav = true,
    this.cubit,
  });

  final bool showBottomNav;
  final ProgressCubit? cubit;

  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _ProgressViewState extends State<ProgressView> {
  int _selectedIndex = 3;
  ProgressCubit? _ownedCubit;

  ProgressCubit get _cubit => widget.cubit ?? _ownedCubit!;

  @override
  void initState() {
    super.initState();
    if (widget.cubit == null) {
      _ownedCubit = ProgressCubit();
    }
  }

  @override
  void dispose() {
    _ownedCubit?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ProgressCubit>.value(
      value: _cubit,
      child: Theme(
        data: Theme.of(context).copyWith(
          navigationBarTheme: NavigationBarThemeData(
            height: AppDimensions.bottomNavHeight,
            backgroundColor: AppColors.white,
            indicatorColor: AppColors.primaryLight,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 20,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              );
            }),
          ),
        ),
        child: Scaffold(
          backgroundColor: const Color(0xFFF7F8FC),
          appBar: AppBar(
            toolbarHeight: 78,
            backgroundColor: AppColors.white,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 20,
            title: const Text(
              'Your progress',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: () => _cubit.refresh(),
                icon: const Icon(Icons.refresh, color: AppColors.textSecondary),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: BlocBuilder<ProgressCubit, ProgressState>(
              builder: (context, state) {
                return RefreshIndicator(
                  onRefresh: _cubit.refresh,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.errorMessage != null) ...[
                          _ErrorBanner(
                            message: state.errorMessage!,
                            onRetry: _cubit.refresh,
                          ),
                          const SizedBox(height: 12),
                        ],
                        ProgressStreakCard(
                          headline: state.streakHeadline,
                          body: state.streakBody,
                          isLoading: state.showPracticePlaceholders,
                        ),
                        const SizedBox(height: 12),
                        WeeklyActivityCard(
                          weekRangeLabel: state.weekRangeLabel,
                          dailyMinutes: state.weeklyMinutesByDay,
                          weeklyTotalMinutes: state.weeklyMinutesTotal,
                          percentChange: state.weeklyPercentChange,
                          isLoading: state.showPracticePlaceholders,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: ProgressStatCard(
                                iconAsset: 'chat_bubbles.svg',
                                value: state.showPracticePlaceholders
                                    ? '--'
                                    : '${state.conversationsCompleted}',
                                label: 'Conversations completed',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ProgressStatCard(
                                iconAsset: 'book-open.svg',
                                // Vocabulary has no mastery/learned state yet.
                                // Show saved words (same source as Home).
                                value: (!state.hasWordsLoaded &&
                                        state.showPracticePlaceholders)
                                    ? '--'
                                    : (state.hasWordsLoaded
                                        ? '${state.wordsSaved}'
                                        : '--'),
                                label: 'Words saved',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ConversationScoreCard(
                          overallScore: state.averageOverallScore,
                          grammarScore: state.averageGrammarScore,
                          vocabularyScore: state.averageVocabularyScore,
                          conversationScore: state.averageConversationScore,
                          isLoading: state.showPracticePlaceholders,
                        ),
                        const SizedBox(height: 14),
                        ProgressLevelCaption(
                          caption: state.levelCaption,
                          isLoading: state.showProfilePlaceholders,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          bottomNavigationBar: (widget.showBottomNav
              ? CustomBottomNavBar(
                  currentIndex: _selectedIndex,
                  onTap: (index) {
                    if (index == 2) {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const VocabularyView(),
                        ),
                      );
                      return;
                    }
                    if (index == 3) {
                      setState(() => _selectedIndex = 3);
                      _cubit.refresh();
                    }
                  },
                  items: [
                    BottomNavItem(
                      label: 'Home',
                      icon: Icons.home_outlined,
                    ),
                    BottomNavItem(
                      label: 'Practice',
                      icon: Icons.forum_outlined,
                      iconAsset: AppAssets.icon('messages-square.svg'),
                    ),
                    BottomNavItem(
                      label: 'Vocabulary',
                      icon: Icons.menu_book_outlined,
                      iconAsset: AppAssets.icon('book-open.svg'),
                    ),
                    BottomNavItem(
                      label: 'Progress',
                      icon: Icons.bar_chart_outlined,
                      iconAsset: AppAssets.icon('Progress.svg'),
                    ),
                    BottomNavItem(
                      label: 'Profile',
                      icon: Icons.person_outline,
                      iconAsset: AppAssets.icon('user-round.svg'),
                    ),
                  ],
                )
              : null),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 11,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
