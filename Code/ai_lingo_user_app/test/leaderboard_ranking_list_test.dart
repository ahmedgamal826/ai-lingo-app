import 'package:ai_lingo_user_app/features/leaderboard/models/leaderboard_models.dart';
import 'package:ai_lingo_user_app/features/leaderboard/services/leaderboard_service.dart';
import 'package:ai_lingo_user_app/features/leaderboard/viewmodels/leaderboard_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

LeaderboardEntry entry({
  required String uid,
  required int rank,
  required String name,
  required int points,
  required int quizCount,
  bool isCurrentUser = false,
}) {
  return LeaderboardEntry(
    uid: uid,
    rank: rank,
    initials: LeaderboardService.initialsFor(name),
    name: name,
    points: points,
    quizCount: quizCount,
    isCurrentUser: isCurrentUser,
  );
}

void main() {
  test('ranking list includes all learners even when fewer than 4', () {
    final ranked = [
      entry(
        uid: 'ae',
        rank: 1,
        name: 'Ahmed Elnemr',
        points: 5,
        quizCount: 1,
        isCurrentUser: true,
      ),
      entry(
        uid: 'di',
        rank: 2,
        name: 'dina',
        points: 0,
        quizCount: 1,
      ),
    ];

    final split = LeaderboardCubit.splitEntries(ranked);

    expect(split.top.length, 2);
    // Full ranked list (not truncated after podium).
    expect(split.rest.length, 2);
    expect(split.rest.map((e) => e.uid), ['ae', 'di']);
    expect(split.rest.first.isCurrentUser, isTrue);
    expect(split.rest.where((e) => e.isCurrentUser).length, 1);
  });

  test('ranking list keeps learners outside the podium', () {
    final ranked = [
      for (var i = 1; i <= 5; i++)
        entry(
          uid: 'u$i',
          rank: i,
          name: 'Learner $i',
          points: 100 - i,
          quizCount: 1,
          isCurrentUser: i == 5,
        ),
    ];

    final split = LeaderboardCubit.splitEntries(ranked);
    expect(split.top.length, 3);
    expect(split.rest.length, 5);
    expect(split.rest.last.uid, 'u5');
    expect(split.rest.last.isCurrentUser, isTrue);
  });
}
