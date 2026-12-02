import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../leaderboard/views/leaderboard_view.dart';
import '../../profile/services/profile_storge.dart';
import '../../scenarios/views/ai_conversation_view.dart';
import '../../vocabulary/views/word_detail_view.dart';
import '../core/widgets/custom_app_bar.dart';
import '../core/widgets/custom_bottom_nav_bar.dart';
import '../models/home_models.dart';
import '../viewmodels/home_cubit.dart';
import '../viewmodels/home_state.dart';
import '../widgets/daily_momentum_card.dart';
import '../widgets/home_scale.dart';
import '../widgets/home_section_header.dart';
import '../widgets/learner_overview_header.dart';
import '../widgets/learning_statistics_row.dart';
import '../widgets/saved_word_preview_card.dart';
import '../widgets/scenario_suggestion_card.dart';
import 'main_shell_view.dart';

/// Home screen View — UI + navigation wiring into Practice / Vocabulary.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    this.showBottomNav = true,
    this.cubit,
  });

  /// When false, the root [MainShellView] owns the bottom navigation bar.
  final bool showBottomNav;

  /// Optional externally owned cubit (MainShell refresh path).
  final HomeCubit? cubit;

  @override
  Widget build(BuildContext context) {
    if (cubit != null) {
      return BlocProvider<HomeCubit>.value(
        value: cubit!,
        child: _HomeViewBody(showBottomNav: showBottomNav),
      );
    }
    return BlocProvider(
      create: (_) {
        ProfileStorage.loadLevel(); // reads the saved level for the header
        return HomeCubit();
      },
      child: _HomeViewBody(showBottomNav: showBottomNav),
    );
  }
}

class _HomeViewBody extends StatefulWidget {
  const _HomeViewBody({required this.showBottomNav});

  final bool showBottomNav;

  @override
  State<_HomeViewBody> createState() => _HomeViewBodyState();
}

class _HomeViewBodyState extends State<_HomeViewBody>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileStorage.loadLevel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<HomeCubit>().refreshHomeData();
    }
  }

  void _openPracticeTab(BuildContext context) {
    MainShellController.maybeOf(context)?.selectTab(1);
  }

  void _openVocabularyTab(BuildContext context) {
    MainShellController.maybeOf(context)?.selectTab(2);
  }

  void _openNotifications(BuildContext context) {
    Navigator.of(context).pushNamed('/profile/notifications');
  }

  Future<void> _openLeaderboard(BuildContext context) async {
    final tab = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(builder: (_) => const LeaderboardView()),
    );
    if (!context.mounted || tab == null) return;
    MainShellController.maybeOf(context)?.selectTab(tab);
  }

  Future<void> _openScenario(
    BuildContext context,
    ScenarioSuggestion suggestion,
  ) async {
    final scenario = context.read<HomeCubit>().resolveScenario(suggestion);
    if (scenario == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This scenario is not available yet.')),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AiConversationView(scenario: scenario),
      ),
    );
    if (context.mounted) {
      await context.read<HomeCubit>().refreshHomeData();
    }
  }

  Future<void> _onPronounce(BuildContext context) async {
    final message = await context.read<HomeCubit>().pronounceSavedWord();
    if (!context.mounted || message == null) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openWordDetails(BuildContext context) async {
    final preview = context.read<HomeCubit>().state.savedWord;
    if (preview.isEmpty) {
      _openVocabularyTab(context);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => WordDetailView(
          word: preview.word,
          phonetic: preview.phonetic.isEmpty
              ? '/…/'
              : preview.phonetic,
          meaning: preview.definition,
          example: preview.example.isEmpty
              ? 'Open Vocabulary to add an example sentence.'
              : preview.example,
          source: 'Saved vocabulary',
          isFavorite: preview.isFavorite,
        ),
      ),
    );
    if (context.mounted) {
      await context.read<HomeCubit>().refreshHomeData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = homeScale(context, AppDimensions.screenPadding);
    final sectionGap = homeScale(context, AppDimensions.spaceLg);

    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: const Color(0xFFF7F8FC),
          appBar: CustomAppBar(
            title: AppStrings.appBarTitle,
            centerTitle: false,
            backgroundColor: AppColors.white,
            titleStyle: AppTextStyles.appBarTitle,
            height: AppDimensions.appBarHeightLg,
          ),
          body: RefreshIndicator(
            onRefresh: () => context.read<HomeCubit>().refreshHomeData(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontal,
                horizontal,
                horizontal,
                homeScale(context, AppDimensions.spaceXl),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppDimensions.designWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Level from SharedPreferences; updates when changed in
                      // Learning Preferences.
                      ValueListenableBuilder<SavedLevel?>(
                        valueListenable: ProfileStorage.level,
                        builder: (context, level, _) => LearnerOverviewHeader(
                          initials: state.userInitials,
                          greeting: state.greeting,
                          levelLabel: level == null
                              ? state.levelLabel
                              : '${level.code} · ${level.title}',
                          rankLabel: state.rankLabel,
                          unreadCount: state.unreadCount,
                          onNotificationsTap: () =>
                              _openNotifications(context),
                          onLeaderboardTap: () => _openLeaderboard(context),
                        ),
                      ),
                      SizedBox(height: sectionGap),
                      DailyMomentumCard(
                        streakLabel: state.streakLabel,
                        progressLabel: state.progressLabel,
                        progressPercentLabel: state.progressPercentLabel,
                        progress: state.progressFraction,
                        onStartPracticing: () => _openPracticeTab(context),
                      ),
                      SizedBox(height: sectionGap),
                      HomeSectionHeader(
                        title: AppStrings.suggestedPracticeTitle,
                        actionLabel: AppStrings.viewAll,
                        onActionTap: () => _openPracticeTab(context),
                      ),
                      SizedBox(height: homeScale(context, 10)),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < state.scenarios.length; i++) ...[
                            if (i > 0) SizedBox(width: homeScale(context, 10)),
                            Expanded(
                              child: ScenarioSuggestionCard(
                                scenario: state.scenarios[i],
                                onTap: () =>
                                    _openScenario(context, state.scenarios[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: sectionGap),
                      HomeSectionHeader(
                        title: AppStrings.vocabularyTitle,
                        actionLabel: AppStrings.seeAll,
                        onActionTap: () => _openVocabularyTab(context),
                      ),
                      SizedBox(height: homeScale(context, AppDimensions.spaceSm)),
                      SavedWordPreviewCard(
                        preview: state.savedWord,
                        isSpeaking: state.isSpeakingWord,
                        onPlayTap: () => _onPronounce(context),
                        onCardTap: () => _openWordDetails(context),
                      ),
                      SizedBox(height: sectionGap),
                      LearningStatisticsRow(stats: state.stats),
                      if (state.statsError != null) ...[
                        SizedBox(height: homeScale(context, 8)),
                        Text(
                          state.statsError!,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          bottomNavigationBar: widget.showBottomNav
              ? CustomBottomNavBar(
                  currentIndex: state.selectedNavIndex,
                  items: MainShellView.navItems,
                  onTap: (index) {
                    context.read<HomeCubit>().selectTab(index);
                    MainShellController.maybeOf(context)?.selectTab(index);
                  },
                )
              : null,
        );
      },
    );
  }
}
