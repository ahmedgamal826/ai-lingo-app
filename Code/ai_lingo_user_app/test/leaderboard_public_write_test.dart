import 'package:ai_lingo_user_app/features/leaderboard/services/leaderboard_public_write.dart';
import 'package:ai_lingo_user_app/features/leaderboard/services/leaderboard_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeaderboardPublicWrite', () {
    test('registration payload is public-only with zeros', () {
      final payload = LeaderboardPublicWrite.registrationPayload(
        uid: 'u1',
        displayName: 'Ahmed',
        now: DateTime(2026, 12, 3),
      );
      expect(payload['userId'], 'u1');
      expect(payload['displayName'], 'Ahmed');
      expect(payload['role'], 'user');
      expect(payload['totalPoints'], 0);
      expect(payload['totalQuizCount'], 0);
      expect(payload['weeklyPoints'], 0);
      expect(payload['weeklyQuizCount'], 0);
      expect(payload.containsKey('email'), isFalse);
      expect(payload.containsKey('settings'), isFalse);
      expect(payload['source'], LeaderboardPublicWrite.sourceRegistration);
    });

    test('quiz submit increments weekly when same week', () {
      final payload = LeaderboardPublicWrite.quizSubmitPayload(
        uid: 'u1',
        displayName: 'Ahmed',
        earnedPoints: 5,
        sameWeek: true,
        now: DateTime(2026, 12, 3),
      );
      expect(payload['totalPoints'], isA<FieldValue>());
      expect(payload['weeklyPoints'], isA<FieldValue>());
      expect(payload.containsKey('email'), isFalse);
    });

    test('quiz submit resets weekly when week changed', () {
      final payload = LeaderboardPublicWrite.quizSubmitPayload(
        uid: 'u1',
        displayName: 'Ahmed',
        earnedPoints: 5,
        sameWeek: false,
        now: DateTime(2026, 12, 3),
      );
      expect(payload['weeklyPoints'], 5);
      expect(payload['weeklyQuizCount'], 1);
    });

    test('isSameLocalWeek uses Monday boundaries', () {
      final monday = LeaderboardService.startOfWeek(DateTime(2026, 12, 3));
      expect(
        LeaderboardPublicWrite.isSameLocalWeek(monday, DateTime(2026, 12, 6)),
        isTrue,
      );
      expect(
        LeaderboardPublicWrite.isSameLocalWeek(
          monday.subtract(const Duration(days: 7)),
          DateTime(2026, 12, 3),
        ),
        isFalse,
      );
    });
  });

  group('LeaderboardService week helpers', () {
    test('startOfWeek is Monday', () {
      final start = LeaderboardService.startOfWeek(DateTime(2026, 12, 3));
      expect(start.weekday, DateTime.monday);
    });
  });
}
