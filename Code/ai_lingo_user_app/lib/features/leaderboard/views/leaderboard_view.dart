import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../home/core/widgets/custom_bottom_nav_bar.dart';
import '../../home/views/main_shell_view.dart';
import '../core/widgets/custom_app_bar.dart';
import '../models/leaderboard_models.dart';
import '../viewmodels/leaderboard_cubit.dart';
import '../viewmodels/leaderboard_state.dart';
import '../widgets/leaderboard_period_tabs.dart';
import '../widgets/leaderboard_podium_card.dart';
import '../widgets/leaderboard_ranking_row.dart';
import '../widgets/leaderboard_table_header.dart';

/// Leaderboard screen View — UI only.
///
/// Opened with [Navigator.push] above [MainShellView]. Bottom-nav taps pop
/// with the target tab index so the shell can switch to the real section.
class LeaderboardView extends StatelessWidget {
  const LeaderboardView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LeaderboardCubit(),
      child: const _LeaderboardViewBody(),
    );
  }
}

class _LeaderboardViewBody extends StatelessWidget {
  const _LeaderboardViewBody();

  void _onNavTap(BuildContext context, int index) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop<int>(index);
      return;
    }
    context.read<LeaderboardCubit>().selectTab(index);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LeaderboardCubit, LeaderboardState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: const Color(0xFFF7F8FC),
          appBar: CustomAppBar(
            title: AppStrings.leaderboardTitle,
            subtitle: AppStrings.leaderboardSubtitle,
            centerTitle: false,
            backgroundColor: AppColors.white,
            titleStyle: AppTextStyles.pageTitle,
            subtitleStyle: AppTextStyles.pageSubtitle,
            height: AppDimensions.appBarHeightLg,
            leadingWidth: 56,
            titleSpacing: AppDimensions.spaceMd,
            leading: const AppBackButton(),
          ),
          body: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => context.read<LeaderboardCubit>().load(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.screenPadding,
                    AppDimensions.screenPadding,
                    AppDimensions.screenPadding,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: LeaderboardPeriodTabs(
                      period: state.period,
                      onChanged: context.read<LeaderboardCubit>().selectPeriod,
                    ),
                  ),
                ),
                if (state.status == LeaderboardStatus.loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimensions.screenPadding,
                      AppDimensions.spaceLg,
                      AppDimensions.screenPadding,
                      AppDimensions.spaceXl,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        if (state.status == LeaderboardStatus.error)
                          _MessageCard(
                            title: 'Could not load leaderboard',
                            body: state.errorMessage ??
                                'Something went wrong. Please try again.',
                            actionLabel: 'Retry',
                            onAction: () =>
                                context.read<LeaderboardCubit>().load(),
                          )
                        else if (state.status == LeaderboardStatus.empty ||
                            (state.topLearners.isEmpty &&
                                state.ranking.isEmpty))
                          _MessageCard(
                            title: state.sourceCollectionEmpty
                                ? 'Rankings are not available yet'
                                : (state.isWeekly
                                    ? 'No weekly rankings yet'
                                    : 'No overall rankings yet'),
                            body: state.sourceCollectionEmpty
                                ? 'No public rankings yet. Complete a weekly quiz to '
                                    'appear here. Rankings use public leaderboard data '
                                    'only — other learners’ private profiles are never read.'
                                : (state.isWeekly
                                    ? 'No weekly quiz scores for this week yet. '
                                        'Overall points are not used on this tab.'
                                    : 'No overall ranking entries yet. '
                                        'Complete a weekly quiz to earn points.'),
                            actionLabel: 'Refresh',
                            onAction: () =>
                                context.read<LeaderboardCubit>().load(),
                          )
                        else ...[
                          LeaderboardPodiumCard(
                            caption: state.podiumCaption,
                            topLearners: state.topLearners,
                          ),
                          const SizedBox(height: AppDimensions.spaceLg),
                          if (state.ranking.isNotEmpty) ...[
                            const LeaderboardTableHeader(),
                            const SizedBox(height: AppDimensions.spaceSm),
                            for (var i = 0; i < state.ranking.length; i++) ...[
                              if (i > 0)
                                const SizedBox(height: AppDimensions.spaceXs),
                              LeaderboardRankingRow(entry: state.ranking[i]),
                            ],
                          ],
                        ],
                      ]),
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: CustomBottomNavBar(
            currentIndex: state.selectedNavIndex,
            items: MainShellView.navItems,
            onTap: (index) => _onNavTap(context, index),
          ),
        );
      },
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.indicatorInactive),
      ),
      child: Column(
        children: [
          Text(title, style: AppTextStyles.cardTitle, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            body,
            style: AppTextStyles.bodySecondary.copyWith(height: 1.45),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel,
              style: AppTextStyles.link.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
