import 'package:ai_lingo_user_app/features/leaderboard/services/leaderboard_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeaderboardService helpers', () {
    test('reads from the dedicated leaderboard collection path', () {
      expect(LeaderboardService.collectionPath, 'leaderboard');
      // Must never query private users docs for rankings.
      expect(LeaderboardService.privateUsersCollection, 'users');
      expect(
        LeaderboardService.collectionPath,
        isNot(LeaderboardService.privateUsersCollection),
      );
    });

    test('startOfWeek is Monday local', () {
      final wednesday = DateTime(2026, 12, 2, 15, 30);
      final start = LeaderboardService.startOfWeek(wednesday);
      expect(start.weekday, DateTime.monday);
      expect(start.year, 2026);
      expect(start.month, 11);
      expect(start.day, 30);
    });

    test('formatWeekRange same month', () {
      final start = DateTime(2026, 11, 9);
      final end = DateTime(2026, 11, 16);
      expect(
        LeaderboardService.formatWeekRange(start, end),
        'NOV 9–15',
      );
    });

    test('initialsFor builds two-letter initials', () {
      expect(LeaderboardService.initialsFor('Ahmed Elnemr'), 'AE');
      expect(LeaderboardService.initialsFor('Sofia'), 'SO');
      expect(LeaderboardService.initialsFor('  '), '?');
    });
  });
}
