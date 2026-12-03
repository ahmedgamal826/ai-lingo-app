import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/leaderboard_models.dart';
import '../services/leaderboard_service.dart';
import 'leaderboard_state.dart';

/// ViewModel for the Leaderboard feature.
class LeaderboardCubit extends Cubit<LeaderboardState> {
  LeaderboardCubit({LeaderboardService? service})
      : _service = service ?? LeaderboardService(),
        super(LeaderboardState.initial()) {
    load();
  }

  final LeaderboardService _service;
  bool _loading = false;

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    emit(
      state.copyWith(
        status: LeaderboardStatus.loading,
        clearError: true,
      ),
    );

    try {
      final weekly = await _service.loadWeekly();
      final overall = await _service.loadOverall();

      final weeklySplit = splitEntries(weekly.entries);
      final overallSplit = splitEntries(overall.entries);
      final hasAny =
          weekly.entries.isNotEmpty || overall.entries.isNotEmpty;
      final sourceEmpty = weekly.sourceCollectionEmpty &&
          overall.sourceCollectionEmpty;

      if (isClosed) return;
      emit(
        state.copyWith(
          status: hasAny ? LeaderboardStatus.ready : LeaderboardStatus.empty,
          weeklyTop: weeklySplit.top,
          weeklyRanking: weeklySplit.rest,
          overallTop: overallSplit.top,
          overallRanking: overallSplit.rest,
          weeklyCaption: weekly.weekLabel,
          overallCaption: overall.weekLabel,
          sourceCollectionEmpty: sourceEmpty,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: LeaderboardStatus.error,
          errorMessage: _friendlyError(error),
          weeklyTop: const [],
          weeklyRanking: const [],
          overallTop: const [],
          overallRanking: const [],
          sourceCollectionEmpty: false,
        ),
      );
    } finally {
      _loading = false;
    }
  }

  void selectPeriod(LeaderboardPeriod period) {
    if (period == state.period) return;
    emit(state.copyWith(period: period));
  }

  void selectTab(int index) {
    if (index == state.selectedNavIndex) return;
    emit(state.copyWith(selectedNavIndex: index));
  }

  /// Podium order is [2nd, 1st, 3rd] to match the existing UI layout.
  ///
  /// [rest] is the **full** ranked list (same order / ranks as [ranked]) so
  /// learners outside — and inside — the podium still appear in the table.
  /// Each uid appears once; [isCurrentUser] is set by the service.
  static ({List<LeaderboardEntry> top, List<LeaderboardEntry> rest})
      splitEntries(List<LeaderboardEntry> ranked) {
    if (ranked.isEmpty) {
      return (top: const [], rest: const []);
    }

    final first = ranked[0];
    final second = ranked.length > 1 ? ranked[1] : null;
    final third = ranked.length > 2 ? ranked[2] : null;

    final top = <LeaderboardEntry>[
      ?second,
      first,
      ?third,
    ];

    return (
      top: top,
      rest: ranked,
    );
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('permission-denied') || text.contains('permission')) {
      return 'Could not load the leaderboard (permission denied). '
          'Ask an admin to allow authenticated learners to read '
          'the public leaderboard collection.';
    }
    if (text.contains('unavailable') || text.contains('network')) {
      return 'Network error while loading the leaderboard. Try again.';
    }
    return 'Could not load the leaderboard. Please try again.';
  }
}
