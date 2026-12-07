import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_strings.dart';
import '../../profile/models/learner_profile_model.dart';
import '../../progress/services/learner_progress_service.dart';
import '../../scenarios/models/practise_session_models.dart';
import '../../scenarios/models/scenario_models.dart';
import '../../scenarios/services/practise_activity_metrics.dart';
import '../../scenarios/services/practise_session_service.dart';
import '../../scenarios/viewmodels/scenarios_state.dart';
import '../../vocabulary/services/vocabulary_pronunciation_service.dart';
import '../../vocabulary/services/vocabulary_service.dart';
import '../../notifications/services/user_notifications_service.dart';
import '../models/home_models.dart';
import 'home_state.dart';

/// ViewModel for the Home feature.
class HomeCubit extends Cubit<HomeState> {
  HomeCubit({
    PractiseSessionService? practiseSessionService,
    LearnerProgressService? progressService,
    VocabularyService? vocabularyService,
    VocabularyPronunciationService? pronunciationService,
    Future<List<Map<String, dynamic>>> Function()? vocabularyLoader,
    LearnerProfileModel? profile,
  })  : _practiseSessionService =
            practiseSessionService ?? _defaultPractiseService(),
        _progress = progressService ?? LearnerProgressService.instance,
        _vocabularyService = vocabularyService,
        _vocabularyLoader = vocabularyLoader,
        _pronunciation = pronunciationService,
        _profile = profile ?? const LearnerProfileModel(),
        super(
          _initialState(
            profile ?? const LearnerProfileModel(),
            progressService ?? LearnerProgressService.instance,
          ),
        ) {
    refreshHomeData();
    listenToUnreadNotifications();
  }

  static HomeState _initialState(
    LearnerProfileModel profile,
    LearnerProgressService progress,
  ) {
    final firstName = _firstNameFrom(profile.fullName);
    progress.applyDailyGoalLabel(profile.dailyGoal);
    final base = HomeState.initial().copyWith(
      userInitials: profile.avatarInitials.isEmpty
          ? 'L'
          : profile.avatarInitials,
      userName: firstName,
      levelLabel: '${profile.level} · Keep it going!',
      minutesGoal: progress.minutesGoal,
    );

    final snapshot = progress.lastSnapshot;
    if (snapshot == null || !progress.hasPracticeCache) {
      return base;
    }

    final minutesDone = snapshot.minutesToday;
    final percent = PractiseActivityMetrics.progressPercent(
      minutesDone: minutesDone,
      minutesGoal: progress.minutesGoal,
    );
    final words = progress.hasWordsCache ? progress.wordsSaved : null;
    return base.copyWith(
      isLoadingStats: false,
      hasLoadedStats: true,
      minutesDone: minutesDone,
      progressPercent: percent,
      streakLabel: progress.streakLabel,
      stats: [
        LearningStat(
          value: '${snapshot.completedSessions}',
          label: AppStrings.conversationsLabel,
        ),
        LearningStat(
          value: words != null ? '$words' : '--',
          label: AppStrings.wordsSavedLabel,
        ),
        LearningStat(
          value: snapshot.hasAverageScore
              ? '${snapshot.averageScorePercent}%'
              : '--',
          label: AppStrings.avgScoreLabel,
        ),
      ],
    );
  }

  static PractiseSessionService _defaultPractiseService() {
    try {
      return FirestorePractiseSessionService();
    } catch (_) {
      return const NoOpPractiseSessionService();
    }
  }

  final PractiseSessionService _practiseSessionService;
  final LearnerProgressService _progress;
  final VocabularyService? _vocabularyService;
  final Future<List<Map<String, dynamic>>> Function()? _vocabularyLoader;
  final VocabularyPronunciationService? _pronunciation;
  LearnerProfileModel _profile;

  Future<void>? _refreshFuture;
  StreamSubscription<int>? _unreadSubscription;
  bool _hasLoadedPracticeStats = false;
  bool _hasLoadedVocabulary = false;
  int _refreshGeneration = 0;

  LearnerProfileModel get profile => _profile;

  void listenToUnreadNotifications() {
    try {
      _unreadSubscription ??= UserNotificationsService()
          .watchUnreadCount()
          .listen((count) {
        if (!isClosed) emit(state.copyWith(unreadCount: count));
      });
    } catch (_) {
      // Home remains usable when authentication is not ready yet.
    }
  }

  @override
  Future<void> close() async {
    await _unreadSubscription?.cancel();
    await super.close();
  }

  /// Keeps Home greeting / daily goal in sync with Profile preferences.
  void syncProfile(LearnerProfileModel profile) {
    _profile = profile;
    _progress.applyDailyGoalLabel(profile.dailyGoal);
    final firstName = _firstNameFrom(profile.fullName);
    final goal = _progress.minutesGoal;
    final percent = PractiseActivityMetrics.progressPercent(
      minutesDone: state.minutesDone,
      minutesGoal: goal,
    );
    if (isClosed) return;
    emit(
      state.copyWith(
        userInitials: profile.avatarInitials.isEmpty
            ? 'L'
            : profile.avatarInitials,
        userName: firstName,
        levelLabel: '${profile.level} · Keep it going!',
        minutesGoal: goal,
        progressPercent: percent,
      ),
    );
  }

  static String _firstNameFrom(String fullName) {
    final first = fullName.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? 'Learner' : first;
  }

  /// Updates the selected bottom-navigation tab when Home owns its own nav.
  void selectTab(int index) {
    if (index == state.selectedNavIndex) return;
    emit(state.copyWith(selectedNavIndex: index));
  }

  /// Reloads practice stats, vocabulary preview/count, and daily momentum.
  Future<void> refreshHomeData() => refreshPracticeStats();

  /// Reloads completed-practice stats from Firestore (or the injected service).
  Future<void> refreshPracticeStats() {
    final inFlight = _refreshFuture;
    if (inFlight != null) return inFlight;

    final future = _refreshPracticeStatsBody();
    _refreshFuture = future;
    return future.whenComplete(() {
      if (identical(_refreshFuture, future)) {
        _refreshFuture = null;
      }
    });
  }

  Future<void> _refreshPracticeStatsBody() async {
    if (isClosed) return;
    final generation = ++_refreshGeneration;
    _progress.applyDailyGoalLabel(_profile.dailyGoal);

    final hadCache = state.hasLoadedStats ||
        _hasLoadedPracticeStats ||
        _progress.hasPracticeCache;
    if (hadCache) {
      emit(
        state.copyWith(
          isRefreshingStats: true,
          isLoadingStats: false,
          clearStatsError: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          isLoadingStats: true,
          isRefreshingStats: false,
          clearStatsError: true,
        ),
      );
    }

    final practiseFuture = () async {
      try {
        return await _practiseSessionService.loadStats();
      } catch (error) {
        return error;
      }
    }();
    final wordsFuture = () async {
      try {
        final loader = _vocabularyLoader;
        return loader != null
            ? await loader()
            : await (_vocabularyService ?? VocabularyService.instance)
                .getWords();
      } catch (error) {
        return error;
      }
    }();

    final results = await Future.wait<Object?>([practiseFuture, wordsFuture]);
    if (isClosed || generation != _refreshGeneration) return;

    PractiseStatsSnapshot? snapshot;
    Object? practiseError;
    final practiseResult = results[0];
    if (practiseResult is PractiseStatsSnapshot) {
      snapshot = practiseResult;
      _hasLoadedPracticeStats = true;
    } else if (practiseResult != null) {
      practiseError = practiseResult;
    }

    SavedWordPreview preview = state.savedWord;
    int? wordsSaved;
    final wordsResult = results[1];
    if (wordsResult is List<Map<String, dynamic>>) {
      wordsSaved = wordsResult.length;
      preview = _previewFromWords(wordsResult);
      _hasLoadedVocabulary = true;
      _progress.applyWordsSaved(wordsSaved);
    } else if (wordsResult is List) {
      wordsSaved = wordsResult.length;
      _hasLoadedVocabulary = true;
      _progress.applyWordsSaved(wordsSaved);
    } else if (preview.isEmpty) {
      preview = SavedWordPreview.empty();
    }

    if (snapshot != null) {
      _applyLoadedData(
        snapshot: snapshot,
        wordsSaved: wordsSaved ??
            (_hasLoadedVocabulary ? _progress.wordsSaved : null),
        preview: preview,
      );
    } else {
      emit(
        state.copyWith(
          isLoadingStats: false,
          isRefreshingStats: false,
          minutesGoal: _progress.minutesGoal,
          savedWord: preview,
          stats: [
            LearningStat(
              value: (_hasLoadedPracticeStats || state.hasLoadedStats)
                  ? '${_progress.conversationsCompleted}'
                  : '--',
              label: AppStrings.conversationsLabel,
            ),
            LearningStat(
              value: wordsSaved != null
                  ? '$wordsSaved'
                  : (_hasLoadedVocabulary || _progress.hasWordsCache
                      ? '${_progress.wordsSaved}'
                      : '--'),
              label: AppStrings.wordsSavedLabel,
            ),
            LearningStat(
              value: (_hasLoadedPracticeStats || state.hasLoadedStats) &&
                      _progress.averageScorePercent > 0
                  ? '${_progress.averageScorePercent}%'
                  : '--',
              label: AppStrings.avgScoreLabel,
            ),
          ],
          statsError: practiseError == null
              ? null
              : 'Could not refresh practice stats. Pull to retry.',
        ),
      );
    }
  }

  void _applyLoadedData({
    required PractiseStatsSnapshot snapshot,
    required int? wordsSaved,
    required SavedWordPreview preview,
  }) {
    final minutesGoal = _progress.minutesGoal;
    final minutesDone = snapshot.minutesToday;
    final percent = PractiseActivityMetrics.progressPercent(
      minutesDone: minutesDone,
      minutesGoal: minutesGoal,
    );
    final resolvedWords = wordsSaved ??
        (_hasLoadedVocabulary ? _progress.wordsSaved : null);

    _progress.applyPracticeSnapshot(
      snapshot: snapshot,
      wordsSaved: resolvedWords,
    );

    emit(
      state.copyWith(
        isLoadingStats: false,
        isRefreshingStats: false,
        hasLoadedStats: true,
        clearStatsError: true,
        minutesDone: minutesDone,
        minutesGoal: minutesGoal,
        progressPercent: percent,
        streakLabel: _progress.streakLabel,
        savedWord: preview,
        stats: [
          LearningStat(
            value: '${snapshot.completedSessions}',
            label: AppStrings.conversationsLabel,
          ),
          LearningStat(
            value: resolvedWords != null ? '$resolvedWords' : '--',
            label: AppStrings.wordsSavedLabel,
          ),
          LearningStat(
            value: snapshot.hasAverageScore
                ? '${snapshot.averageScorePercent}%'
                : '--',
            label: AppStrings.avgScoreLabel,
          ),
        ],
      ),
    );
  }

  static SavedWordPreview _previewFromWords(List<Map<String, dynamic>> words) {
    if (words.isEmpty) return SavedWordPreview.empty();
    final first = words.first;
    final word = _readString(first['word'])?.trim() ?? '';
    if (word.isEmpty) return SavedWordPreview.empty();
    final meaning = _readString(first['meaning'])?.trim() ?? '';
    return SavedWordPreview(
      id: _readString(first['id']),
      word: word,
      definition: meaning.isNotEmpty ? meaning : 'No definition yet',
      phonetic: _readString(first['phonetic'])?.trim() ?? '',
      example: _readString(first['example'])?.trim() ?? '',
      isFavorite: first['favorite'] == true,
    );
  }

  static String? _readString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    return value.toString();
  }

  /// Pronounces the Home preview word via the shared TTS service.
  Future<String?> pronounceSavedWord() async {
    final preview = state.savedWord;
    if (preview.isEmpty) {
      return 'Save a vocabulary word before playing pronunciation.';
    }
    if (state.isSpeakingWord) return null;
    emit(state.copyWith(isSpeakingWord: true));
    try {
      await (_pronunciation ?? VocabularyPronunciationService.instance)
          .speakWord(preview.word);
      return null;
    } catch (_) {
      return 'Could not play pronunciation for “${preview.word}”.';
    } finally {
      if (!isClosed) {
        emit(state.copyWith(isSpeakingWord: false));
      }
    }
  }

  /// Maps a Home suggestion card to the Practice [ScenarioItem].
  ScenarioItem? resolveScenario(ScenarioSuggestion suggestion) {
    const titleMap = <String, String>{
      'At a restaurant': 'Restaurant',
      'Job interview': 'Job Interview',
    };
    final mappedTitle = titleMap[suggestion.title];

    for (final item in ScenariosState.initial().scenarios) {
      if (item.iconAsset == suggestion.iconAsset) return item;
      if (mappedTitle != null && item.title == mappedTitle) return item;
      if (item.title == suggestion.title) return item;
    }
    return null;
  }
}
