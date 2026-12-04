import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_strings.dart';
import '../../profile/viewmodels/learner_profile_cubit.dart';
import '../../profile/viewmodels/learner_profile_state.dart';
import '../../profile/views/profile_view.dart';
import '../../progress/viewmodels/progress_cubit.dart';
import '../../progress/views/progress_view.dart';
import '../../vocabulary/views/vocabulary_view.dart';
import '../../scenarios/views/scenarios_view.dart';
import '../core/widgets/custom_bottom_nav_bar.dart';
import '../viewmodels/home_cubit.dart';

import 'home_view.dart';

/// Lets pushed screens (e.g. Leaderboard) request a main-tab change after pop.
class MainShellController extends InheritedWidget {
  const MainShellController({
    super.key,
    required this.selectTab,
    required super.child,
  });

  final ValueChanged<int> selectTab;

  static MainShellController? maybeOf(BuildContext context) {
    return context.getInheritedWidgetOfExactType<MainShellController>();
  }

  @override
  bool updateShouldNotify(MainShellController oldWidget) => false;
}

/// Root shell: keeps tab screens alive without recreating them on tab change.
class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  static const List<BottomNavItem> navItems = [
    BottomNavItem(label: AppStrings.navHome, iconAsset: AppAssets.house),
    BottomNavItem(
      label: AppStrings.navPractice,
      iconAsset: AppAssets.messagesSquare,
    ),
    BottomNavItem(
      label: AppStrings.navVocabulary,
      iconAsset: AppAssets.bookOpen,
    ),
    BottomNavItem(
      label: AppStrings.navProgress,
      iconAsset: AppAssets.chartNoAxesColumn,
    ),
    BottomNavItem(label: AppStrings.navProfile, iconAsset: AppAssets.userRound),
  ];

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView> {
  int _selectedIndex = 0;
  late final HomeCubit _homeCubit;
  late final ProgressCubit _progressCubit;

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    final profileCubit = context.read<LearnerProfileCubit>();
    // Reload after login — the cubit may have been created on splash
    // before Firebase Auth had a signed-in user.
    profileCubit.loadIdentity();
    _homeCubit = HomeCubit(profile: profileCubit.state.profile);
    _progressCubit = ProgressCubit();
    _pages = [
      HomeView(showBottomNav: false, cubit: _homeCubit),
      const ScenariosView(showBottomNav: false),
      const VocabularyView(showBottomNav: false),
      ProgressView(showBottomNav: false, cubit: _progressCubit),
      const ProfileView(),
    ];
  }

  @override
  void dispose() {
    _homeCubit.close();
    _progressCubit.close();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    if (index < 0 || index >= _pages.length) return;
    setState(() => _selectedIndex = index);
    if (index == 0) {
      _homeCubit.syncProfile(
        context.read<LearnerProfileCubit>().state.profile,
      );
      _homeCubit.refreshHomeData();
    } else if (index == 3) {
      _progressCubit.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LearnerProfileCubit, LearnerProfileState>(
      listenWhen: (previous, current) =>
          previous.profile.dailyGoal != current.profile.dailyGoal ||
          previous.profile.fullName != current.profile.fullName ||
          previous.profile.level != current.profile.level ||
          previous.profile.avatarInitials != current.profile.avatarInitials,
      listener: (context, state) {
        _homeCubit.syncProfile(state.profile);
      },
      child: MainShellController(
        selectTab: _selectTab,
        child: Scaffold(
          body: IndexedStack(index: _selectedIndex, children: _pages),
          bottomNavigationBar: CustomBottomNavBar(
            currentIndex: _selectedIndex,
            items: MainShellView.navItems,
            onTap: _selectTab,
          ),
        ),
      ),
    );
  }
}
