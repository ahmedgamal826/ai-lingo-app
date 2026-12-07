import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/leaderboard_models.dart';

/// Reads Weekly / Overall rankings from the dedicated public `leaderboard`
/// collection.
///
/// ## Why this does **not** query `users/{uid}`
///
/// `users` documents contain private fields (`email`, `settings`, etc.).
/// Firestore security rules evaluate at **document** level: a permitted read
/// returns the **entire** document. There is no way for the client to query
/// `Points` / `Quiz` / `name` without also receiving private fields.
///
/// ## How docs get written (Spark, no Cloud Functions)
///
/// Public `leaderboard/{uid}` docs are upserted by the signed-in learner for
/// **their own uid only** when they submit a quiz (same transaction as
/// `users.Points` / `Quiz`). That matches the existing client trust model for
/// points — it is **not** server-authoritative scoring.
///
/// - Overall → `totalPoints` / `totalQuizCount`
/// - Weekly → `weeklyPoints` / `weeklyQuizCount` for the doc's `weekStart`
///   (stale weeks are treated as zero when loading Weekly)
///
/// Docs with `role == admin` are skipped. Optional Admin SDK reconcile remains
/// in `tool/sync_leaderboard` for drift repair only — not required at runtime.
class LeaderboardService {
  LeaderboardService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const _months = <String>[
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  /// Public ranking collection only — never `users`.
  static const String collectionPath = 'leaderboard';

  /// Confirmed unsafe for client ranking queries (private fields on same docs).
  static const String privateUsersCollection = 'users';

  String? get currentUid => _auth.currentUser?.uid;

  Future<LeaderboardSnapshot> loadOverall() async {
    final docs = await _loadLeaderboardDocs();
    final entries = _toRankedEntries(
      docs,
      pointsOf: (d) => d.totalPoints,
      quizCountOf: (d) => d.totalQuizCount,
    );
    return LeaderboardSnapshot(
      entries: entries,
      weekLabel: 'ALL-TIME ACHIEVERS',
      sourceDocumentCount: docs.length,
    );
  }

  Future<LeaderboardSnapshot> loadWeekly({DateTime? now}) async {
    final moment = now ?? DateTime.now();
    final weekStart = startOfWeek(moment);
    final weekEnd = weekStart.add(const Duration(days: 7));
    final docs = await _loadLeaderboardDocs(now: moment);
    final entries = _toRankedEntries(
      docs,
      pointsOf: (d) => d.weeklyPointsForCurrentWeek,
      quizCountOf: (d) => d.weeklyQuizCountForCurrentWeek,
    );
    return LeaderboardSnapshot(
      entries: entries,
      weekLabel: '${formatWeekRange(weekStart, weekEnd)} · THIS WEEK\'S STARS',
      sourceDocumentCount: docs.length,
    );
  }

  /// Monday 00:00 local → next Monday 00:00.
  static DateTime startOfWeek(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  static bool isSameLocalWeek(DateTime? weekStart, DateTime now) {
    if (weekStart == null) return false;
    final current = startOfWeek(now);
    final existing = startOfWeek(weekStart);
    return existing.year == current.year &&
        existing.month == current.month &&
        existing.day == current.day;
  }

  static String formatWeekRange(DateTime start, DateTime endExclusive) {
    final end = endExclusive.subtract(const Duration(days: 1));
    final sameMonth = start.month == end.month;
    if (sameMonth) {
      return '${_months[start.month - 1]} ${start.day}–${end.day}';
    }
    return '${_months[start.month - 1]} ${start.day}–'
        '${_months[end.month - 1]} ${end.day}';
  }

  static String initialsFor(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final word = parts.first;
      return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Future<List<_LeaderboardDoc>> _loadLeaderboardDocs({DateTime? now}) async {
    final snap = await _db.collection(collectionPath).get();
    final clock = now ?? DateTime.now();
    final docs = <_LeaderboardDoc>[];
    for (final doc in snap.docs) {
      final parsed = _LeaderboardDoc.tryParse(doc.id, doc.data(), now: clock);
      if (parsed == null) continue;
      if (parsed.isAdmin) continue;
      docs.add(parsed);
    }
    return docs;
  }

  List<LeaderboardEntry> _toRankedEntries(
    List<_LeaderboardDoc> docs, {
    required int Function(_LeaderboardDoc) pointsOf,
    required int Function(_LeaderboardDoc) quizCountOf,
  }) {
    final uid = currentUid;
    final ranked = docs
        .map(
          (d) => (
            doc: d,
            points: pointsOf(d),
            quizCount: quizCountOf(d),
          ),
        )
        // Keep learners with points/quizzes, and always keep the signed-in
        // user even at 0 so they can see their own rank row.
        .where(
          (row) =>
              row.points > 0 ||
              row.quizCount > 0 ||
              (uid != null && row.doc.userId == uid),
        )
        .toList()
      ..sort((a, b) {
        final byPoints = b.points.compareTo(a.points);
        if (byPoints != 0) return byPoints;
        final byQuiz = b.quizCount.compareTo(a.quizCount);
        if (byQuiz != 0) return byQuiz;
        return a.doc.displayName
            .toLowerCase()
            .compareTo(b.doc.displayName.toLowerCase());
      });

    return [
      for (var i = 0; i < ranked.length; i++)
        LeaderboardEntry(
          uid: ranked[i].doc.userId,
          rank: i + 1,
          initials: initialsFor(ranked[i].doc.displayName),
          name: ranked[i].doc.displayName,
          quizCount: ranked[i].quizCount,
          points: ranked[i].points,
          isCurrentUser: uid != null && ranked[i].doc.userId == uid,
        ),
    ];
  }
}

class _LeaderboardDoc {
  const _LeaderboardDoc({
    required this.userId,
    required this.displayName,
    required this.totalPoints,
    required this.totalQuizCount,
    required this.weeklyPoints,
    required this.weeklyQuizCount,
    required this.weekIsCurrent,
    required this.isAdmin,
  });

  final String userId;
  final String displayName;
  final int totalPoints;
  final int totalQuizCount;
  final int weeklyPoints;
  final int weeklyQuizCount;
  final bool weekIsCurrent;
  final bool isAdmin;

  int get weeklyPointsForCurrentWeek => weekIsCurrent ? weeklyPoints : 0;
  int get weeklyQuizCountForCurrentWeek => weekIsCurrent ? weeklyQuizCount : 0;

  static _LeaderboardDoc? tryParse(
    String docId,
    Map<String, dynamic> data, {
    DateTime? now,
  }) {
    final role = (data['role'] as String?)?.trim().toLowerCase();
    final uid = (data['userId'] as String?)?.trim().isNotEmpty == true
        ? (data['userId'] as String).trim()
        : docId;
    if (uid.isEmpty) return null;

    final name = (data['displayName'] as String?)?.trim();
    DateTime? weekStart;
    final rawWeek = data['weekStart'];
    if (rawWeek is Timestamp) weekStart = rawWeek.toDate();
    if (rawWeek is DateTime) weekStart = rawWeek;

    return _LeaderboardDoc(
      userId: uid,
      displayName: (name == null || name.isEmpty) ? 'Learner' : name,
      totalPoints: _asInt(data['totalPoints']),
      totalQuizCount: _asInt(data['totalQuizCount']),
      weeklyPoints: _asInt(data['weeklyPoints']),
      weeklyQuizCount: _asInt(data['weeklyQuizCount']),
      weekIsCurrent:
          LeaderboardService.isSameLocalWeek(weekStart, now ?? DateTime.now()),
      isAdmin: role == 'admin',
    );
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }
}
