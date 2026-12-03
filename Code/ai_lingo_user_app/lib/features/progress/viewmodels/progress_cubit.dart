import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../profile/services/profile_storge.dart';
import '../../scenarios/models/practise_session_models.dart';
import '../../scenarios/services/practise_session_service.dart';
import '../../vocabulary/services/vocabulary_service.dart';
import '../services/learner_progress_service.dart';
import 'progress_state.dart';

/// Loads Progress-screen aggregates from the authenticated user's Firestore data.
///
/// Cache-first: hydrates from [LearnerProgressService] (shared with Home), then
/// refreshes practice / vocabulary / profile concurrently without blanking
/// previously valid statistics.
class ProgressCubit extends Cubit<ProgressState> {
  ProgressCubit({
    PractiseSessionService? practiseSessionService,
    VocabularyService? vocabularyService,
    LearnerProgressService? progressService,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _practise = practiseSessionService ?? _defaultPractiseService(),
        _vocabulary = vocabularyService ?? VocabularyService.instance,
        _progress = progressService ?? LearnerProgressService.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        super(
          _initialState(
            progressService ?? LearnerProgressService.instance,
            auth ?? FirebaseAuth.instance,
          ),
        ) {
    refresh();
  }

  static PractiseSessionService _defaultPractiseService() {
    try {
      return FirestorePractiseSessionService();
    } catch (_) {
      return const NoOpPractiseSessionService();
    }
  }

  static ProgressState _initialState(
    LearnerProgressService progress,
    FirebaseAuth auth,
  ) {
    progress.bindUid(auth.currentUser?.uid);
    return _stateFromCache(progress);
  }

  static ProgressState _stateFromCache(LearnerProgressService progress) {
    final snapshot = progress.lastSnapshot;
    if (snapshot == null || !progress.hasPracticeCache) {
      return ProgressState(
        isLoading: true,
        hasWordsLoaded: progress.hasWordsCache,
        wordsSaved: progress.hasWordsCache ? progress.wordsSaved : 0,
        levelLabel: progress.levelLabel,
        levelCode: progress.levelCode,
        learningSince: progress.learningSince,
        hasLoadedProfile: progress.hasProfileCache,
      );
    }

    return ProgressState(
      isLoading: false,
      hasLoadedPractice: true,
      hasLoadedProfile: progress.hasProfileCache,
      streakDays: snapshot.streakDays,
      weeklyMinutesByDay: snapshot.weeklyMinutesByDay,
      weeklyMinutesTotal: snapshot.weeklyMinutesTotal,
      weeklyPercentChange: snapshot.weeklyPercentChange,
      weekStart: snapshot.weekStart,
      conversationsCompleted: snapshot.completedSessions,
      wordsSaved: progress.hasWordsCache ? progress.wordsSaved : 0,
      hasWordsLoaded: progress.hasWordsCache,
      averageOverallScore:
          snapshot.hasAverageScore ? snapshot.averageScorePercent : null,
      averageGrammarScore: snapshot.averageGrammarScore,
      averageVocabularyScore: snapshot.averageVocabularyScore,
      averageConversationScore: snapshot.averageConversationScore,
      levelLabel: progress.levelLabel,
      levelCode: progress.levelCode,
      learningSince: progress.learningSince,
    );
  }

  final PractiseSessionService _practise;
  final VocabularyService _vocabulary;
  final LearnerProgressService _progress;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<void>? _refreshFuture;
  int _refreshGeneration = 0;

  Future<void> refresh() {
    final inFlight = _refreshFuture;
    if (inFlight != null) return inFlight;
    final future = _refreshBody();
    _refreshFuture = future;
    return future.whenComplete(() {
      if (identical(_refreshFuture, future)) {
        _refreshFuture = null;
      }
    });
  }

  Future<void> _refreshBody() async {
    if (isClosed) return;
    _progress.bindUid(_auth.currentUser?.uid);
    final generation = ++_refreshGeneration;
    final hadCache = state.hasLoadedPractice || _progress.hasPracticeCache;

    if (hadCache) {
      if (!state.hasLoadedPractice && _progress.hasPracticeCache) {
        emit(_stateFromCache(_progress).copyWith(isRefreshing: true));
      } else {
        emit(state.copyWith(isRefreshing: true, clearError: true));
      }
    } else {
      emit(
        state.copyWith(
          isLoading: true,
          isRefreshing: false,
          clearError: true,
        ),
      );
    }

    // Independent reads — run concurrently.
    final practiseFuture = () async {
      try {
        return await _practise.loadStats();
      } catch (error) {
        return error;
      }
    }();
    final wordsFuture = () async {
      try {
        return await _vocabulary.getWords();
      } catch (error) {
        return error;
      }
    }();
    final profileFuture = () async {
      try {
        return await _loadLearnerProfileMeta();
      } catch (error) {
        return error;
      }
    }();

    final results = await Future.wait<Object?>([
      practiseFuture,
      wordsFuture,
      profileFuture,
    ]);

    if (isClosed || generation != _refreshGeneration) return;

    PractiseStatsSnapshot? snapshot;
    Object? practiseError;
    final practiseResult = results[0];
    if (practiseResult is PractiseStatsSnapshot) {
      snapshot = practiseResult;
    } else if (practiseResult != null) {
      practiseError = practiseResult;
    }

    int? wordsSaved;
    var wordsLoaded = false;
    final wordsResult = results[1];
    if (wordsResult is List) {
      wordsSaved = wordsResult.length;
      wordsLoaded = true;
      _progress.applyWordsSaved(wordsSaved);
    }

    String? levelLabel;
    String? levelCode;
    DateTime? learningSince;
    var profileLoaded = false;
    final profileResult = results[2];
    if (profileResult is _ProfileMeta) {
      levelLabel = profileResult.levelLabel;
      levelCode = profileResult.levelCode;
      learningSince = profileResult.learningSince;
      profileLoaded = true;
      _progress.applyProfileMeta(
        levelLabel: levelLabel,
        levelCode: levelCode,
        learningSince: learningSince,
      );
    }

    if (snapshot == null) {
      emit(
        state.copyWith(
          isLoading: false,
          isRefreshing: false,
          errorMessage: practiseError == null
              ? 'Could not load progress.'
              : 'Could not load progress. Check your connection and retry.',
          wordsSaved: wordsSaved ?? state.wordsSaved,
          hasWordsLoaded: wordsLoaded || state.hasWordsLoaded,
          levelLabel: levelLabel ?? state.levelLabel,
          levelCode: levelCode ?? state.levelCode,
          learningSince: learningSince ?? state.learningSince,
          hasLoadedProfile: profileLoaded || state.hasLoadedProfile,
        ),
      );
      return;
    }

    _progress.applyPracticeSnapshot(
      snapshot: snapshot,
      wordsSaved: wordsSaved,
    );

    emit(
      ProgressState(
        isLoading: false,
        isRefreshing: false,
        hasLoadedPractice: true,
        hasLoadedProfile: profileLoaded || state.hasLoadedProfile,
        streakDays: snapshot.streakDays,
        weeklyMinutesByDay: snapshot.weeklyMinutesByDay,
        weeklyMinutesTotal: snapshot.weeklyMinutesTotal,
        weeklyPercentChange: snapshot.weeklyPercentChange,
        weekStart: snapshot.weekStart,
        conversationsCompleted: snapshot.completedSessions,
        wordsSaved: wordsSaved ?? _progress.wordsSaved,
        hasWordsLoaded: wordsLoaded || _progress.hasWordsCache,
        averageOverallScore:
            snapshot.hasAverageScore ? snapshot.averageScorePercent : null,
        averageGrammarScore: snapshot.averageGrammarScore,
        averageVocabularyScore: snapshot.averageVocabularyScore,
        averageConversationScore: snapshot.averageConversationScore,
        levelLabel: levelLabel ?? state.levelLabel ?? _progress.levelLabel,
        levelCode: levelCode ?? state.levelCode ?? _progress.levelCode,
        learningSince:
            learningSince ?? state.learningSince ?? _progress.learningSince,
      ),
    );
  }

  Future<_ProfileMeta> _loadLearnerProfileMeta() async {
    final cached = await ProfileStorage.getUser();
    String? levelLabel = cached?.level ?? _progress.levelLabel;
    String? levelCode = cached?.levelCode ?? _progress.levelCode;
    DateTime? learningSince = _progress.learningSince;

    final uid = _auth.currentUser?.uid ?? cached?.uid;
    if (uid == null || uid.isEmpty) {
      return _ProfileMeta(levelLabel, levelCode, learningSince);
    }

    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists) {
      return _ProfileMeta(levelLabel, levelCode, learningSince);
    }

    final data = doc.data() ?? {};
    levelLabel = (data['level'] as String?)?.trim().isNotEmpty == true
        ? (data['level'] as String).trim()
        : levelLabel;
    levelCode = (data['levelCode'] as String?)?.trim().isNotEmpty == true
        ? (data['levelCode'] as String).trim()
        : levelCode;

    final created = data['createdAt'];
    if (created is Timestamp) {
      learningSince = created.toDate();
    }

    return _ProfileMeta(levelLabel, levelCode, learningSince);
  }
}

class _ProfileMeta {
  const _ProfileMeta(this.levelLabel, this.levelCode, this.learningSince);

  final String? levelLabel;
  final String? levelCode;
  final DateTime? learningSince;
}
