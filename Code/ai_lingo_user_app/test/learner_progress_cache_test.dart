import 'package:ai_lingo_user_app/features/progress/services/learner_progress_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LearnerProgressService progress;

  setUp(() {
    progress = LearnerProgressService.instance..clear();
  });

  tearDown(() {
    LearnerProgressService.instance.clear();
  });

  test('bindUid clears cache when the account changes', () {
    progress.bindUid('user-a');
    progress.applyPracticeSnapshot(
      snapshot: const PractiseStatsSnapshot(
        completedSessions: 3,
        averageScorePercent: 80,
        inProgressSessions: 0,
        scoredEvaluations: 2,
        minutesToday: 12,
        streakDays: 4,
        weeklyMinutesByDay: [2, 2, 2, 2, 2, 2, 0],
      ),
      wordsSaved: 5,
    );
    expect(progress.hasPracticeCache, isTrue);
    expect(progress.conversationsCompleted, 3);

    progress.bindUid('user-b');
    expect(progress.hasPracticeCache, isFalse);
    expect(progress.conversationsCompleted, 0);
    expect(progress.wordsSaved, 0);
    expect(progress.cachedUid, 'user-b');
  });

  test('clear drops all cached statistics', () {
    progress.bindUid('user-a');
    progress.applyWordsSaved(9);
    progress.applyProfileMeta(levelCode: 'B1', levelLabel: 'Intermediate');
    progress.clear();
    expect(progress.hasWordsCache, isFalse);
    expect(progress.hasProfileCache, isFalse);
    expect(progress.levelCode, isNull);
    expect(progress.cachedUid, isNull);
  });
}
