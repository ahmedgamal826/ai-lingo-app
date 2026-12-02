import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/quiz_result_models.dart';
import '../models/scenario_models.dart';
import '../models/weekly_test_models.dart';
import '../services/firestore_weekly_test_service.dart';
import 'scenarios_state.dart';

/// ViewModel for the Practice Scenarios / Weekly Test feature.
class ScenariosCubit extends Cubit<ScenariosState> {
  ScenariosCubit({FirestoreWeeklyTestService? service})
      : _service = service ?? FirestoreWeeklyTestService.instance,
        super(ScenariosState.initial()) {
    _startTicker();
    loadWeeklyTest();
  }

  final FirestoreWeeklyTestService _service;
  Timer? _ticker;
  bool _isStartingQuiz = false;
  bool _isOpeningResults = false;

  Future<void> loadWeeklyTest() async {
    emit(state.copyWith(weeklyLoad: WeeklyLoadStatus.loading));
    try {
      await _service.load();
      if (isClosed) return;
      if (!_service.isLoaded) {
        emit(state.copyWith(weeklyLoad: WeeklyLoadStatus.empty));
        return;
      }
      emit(
        state.copyWith(
          weeklyTest: _service.buildInfo(DateTime.now()),
          latestAttempt: _service.currentUserAttempt,
          weeklyLoad: WeeklyLoadStatus.ready,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(state.copyWith(weeklyLoad: WeeklyLoadStatus.error));
    }
  }

  void selectTab(PracticeTab tab) {
    if (tab == state.selectedTab) return;
    emit(state.copyWith(selectedTab: tab));
  }

  void selectNav(int index) {
    if (index == state.selectedNavIndex) return;
    emit(state.copyWith(selectedNavIndex: index));
  }

  bool get canStartWeeklyTest =>
      !_isStartingQuiz &&
          state.weeklyLoad == WeeklyLoadStatus.ready &&
          state.weeklyTestStatus == WeeklyTestStatus.active;

  bool beginWeeklyTestSession() {
    if (!canStartWeeklyTest) return false;
    _isStartingQuiz = true;
    return true;
  }

  void clearWeeklyTestStartLock() {
    _isStartingQuiz = false;
  }

  bool get canOpenWeeklyResults =>
      !_isOpeningResults &&
          state.weeklyTestStatus == WeeklyTestStatus.closed &&
          resolveAttemptResult() != null;

  bool beginWeeklyResultsSession() {
    if (!canOpenWeeklyResults) return false;
    _isOpeningResults = true;
    return true;
  }

  void clearWeeklyResultsOpenLock() {
    _isOpeningResults = false;
  }

  /// The learner's real attempt, or null when there is none.
  QuizAttemptResult? resolveAttemptResult() => state.latestAttempt;

  /// Saves the attempt in Firestore, then shows the Closed state.
  /// Throws when Firestore rejects it, so the screen can show an error.
  Future<void> saveAttemptResult(QuizAttemptResult result) async {
    await _service.saveAttempt(result);
    if (isClosed) return;
    emit(
      state.copyWith(
        latestAttempt: result,
        weeklyTest: _service.buildInfo(DateTime.now()),
      ),
    );
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isClosed) return;
      emit(state.copyWith(now: DateTime.now()));
    });
  }

  @override
  Future<void> close() {
    _ticker?.cancel();
    return super.close();
  }
}