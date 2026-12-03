import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/constants/app_strings.dart';
import '../../leaderboard/services/leaderboard_public_write.dart';
import '../../leaderboard/services/leaderboard_service.dart';
import '../models/quiz_models.dart';
import '../models/quiz_result_models.dart';
import '../models/weekly_test_models.dart';

/// Loads the current published weekly quiz from Firestore, saves the
/// signed-in learner's attempt, and builds the info shown on the screen.
class FirestoreWeeklyTestService {
  FirestoreWeeklyTestService._();
  static final FirestoreWeeklyTestService instance =
  FirestoreWeeklyTestService._();

  final _db = FirebaseFirestore.instance;
  static const _keys = ['A', 'B', 'C', 'D', 'E', 'F'];

  static const _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _weekdays = <String>[
    'Monday', 'Tuesday', 'Wednesday', 'Thursday',
    'Friday', 'Saturday', 'Sunday',
  ];

  String? quizId;
  int weekNumber = 0;
  String description = '';
  String level = 'B1';
  int allowedAttempts = 1;
  String learnerName = 'Learner';
  DateTime? opensAt;
  DateTime? closesAt;
  QuizSessionConfig? sessionConfig;
  QuizAttemptResult? currentUserAttempt;

  bool get isLoaded => sessionConfig != null && opensAt != null;

  /// Picks the published quiz that is open now, else the next one to open,
  /// else the most recently closed one.
  Future<void> load() async {
    sessionConfig = null;
    currentUserAttempt = null;

    final snap = await _db
        .collection('quizzes')
        .where('published', isEqualTo: true)
        .get();
    if (snap.docs.isEmpty) return;

    final now = DateTime.now();
    DateTime open(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
        (d['opensAt'] as Timestamp).toDate();
    DateTime close(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
        (d['closesAt'] as Timestamp).toDate();

    final docs = snap.docs.toList();
    final active = docs
        .where((d) => !now.isBefore(open(d)) && now.isBefore(close(d)))
        .toList();
    final upcoming = docs.where((d) => now.isBefore(open(d))).toList()
      ..sort((a, b) => open(a).compareTo(open(b)));
    final closed = docs.where((d) => !now.isBefore(close(d))).toList()
      ..sort((a, b) => close(b).compareTo(close(a)));

    final doc = active.isNotEmpty
        ? active.first
        : upcoming.isNotEmpty
        ? upcoming.first
        : closed.first;

    final data = doc.data();
    quizId = doc.id;
    weekNumber = (data['weekNumber'] as num?)?.toInt() ?? 0;
    description = data['description'] as String? ?? '';
    level = data['level'] as String? ?? 'B1';
    allowedAttempts = (data['allowedAttempts'] as num?)?.toInt() ?? 1;
    opensAt = open(doc);
    closesAt = close(doc);

    await _loadLearnerName();

    final qSnap =
    await doc.reference.collection('questions').orderBy('order').get();
    final questions = qSnap.docs.map((q) {
      final m = q.data();
      final opts =
      (m['options'] as List? ?? const []).map((e) => '$e').toList();
      final idx = (m['correctIndex'] as num?)?.toInt() ?? 0;
      return QuizQuestion(
        id: q.id,
        category: m['category'] as String? ?? 'Grammar',
        points: (m['points'] as num?)?.toInt() ?? 5,
        prompt: m['text'] as String? ?? '',
        correctKey: _keys[idx.clamp(0, _keys.length - 1)],
        options: [
          for (var i = 0; i < opts.length && i < _keys.length; i++)
            QuizOption(key: _keys[i], text: opts[i]),
        ],
      );
    }).toList();

    sessionConfig = QuizSessionConfig(
      title: data['title'] as String? ?? 'Weekly Test',
      subtitle: 'WEEK $weekNumber · WEEKLY TEST',
      duration: Duration(
        minutes: (data['durationMinutes'] as num?)?.toInt() ?? 20,
      ),
      questions: questions,
    );

    await _loadMyAttempt();
  }

  Future<void> _loadLearnerName() async {
    learnerName = 'Learner';
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final profile = await _db.collection('users').doc(user.uid).get();
      final name = profile.data()?['name'] as String?;
      if (name != null && name.trim().isNotEmpty) learnerName = name.trim();
    } catch (_) {}
  }

  Future<void> _loadMyAttempt() async {
    currentUserAttempt = null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || quizId == null) return;
    final doc = await _db
        .collection('quizzes')
        .doc(quizId)
        .collection('attempts')
        .doc(uid)
        .get();
    final config = sessionConfig;
    if (!doc.exists || config == null) return;

    final m = doc.data()!;
    final answers = Map<String, String>.from(m['answers'] as Map? ?? {});
    final started = (m['startedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final ended = (m['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final adjusted = (m['adjustedScore'] as num?)?.toInt();
    final raw = (m['score'] as num?)?.toInt() ?? 0;

    currentUserAttempt = QuizResultCalculator.fromSession(
      config: config,
      selectedAnswers: answers,
      startedAt: started,
      endedAt: ended,
      userName: m['name'] as String? ?? learnerName,
      maxAttempts: allowedAttempts,
      earnedPointsOverride: adjusted ?? raw,
      adminAdjustment: adjusted == null || adjusted == raw
          ? null
          : AdminScoreAdjustment(
        reviewedQuestionNumber: 0,
        previousScore: raw,
        adjustedScore: adjusted,
        messageTitle: 'Score updated by your administrator',
        messageBody: 'Your score was adjusted from $raw to $adjusted. '
            '${m['adjustReason'] ?? ''}'
            .trim(),
      ),
    );
  }

  /// Saves the attempt. The rules only allow creating it once.
  /// Throws if Firestore rejects it, so the screen can tell the learner.
  ///
  /// Also updates lifetime aggregates on `users/{uid}` (`Points` / `Quiz`)
  /// and the learner's public `leaderboard/{uid}` doc in the **same**
  /// transaction (Spark-compatible; same client trust model as Points).
  Future<void> saveAttempt(QuizAttemptResult r) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || quizId == null) return;

    final attemptRef = _db
        .collection('quizzes')
        .doc(quizId)
        .collection('attempts')
        .doc(user.uid);
    final userRef = _db.collection('users').doc(user.uid);
    final leaderboardRef =
        _db.collection(LeaderboardService.collectionPath).doc(user.uid);

    await _db.runTransaction((tx) async {
      final existing = await tx.get(attemptRef);
      if (existing.exists) {
        throw StateError('Attempt already submitted for this quiz.');
      }

      final userSnap = await tx.get(userRef);
      final role =
          (userSnap.data()?['role'] as String?)?.trim().toLowerCase();
      final isAdmin = role == 'admin';

      final lbSnap = await tx.get(leaderboardRef);
      final sameWeek = LeaderboardPublicWrite.isSameLocalWeek(
        LeaderboardPublicWrite.weekStartFromData(lbSnap.data()),
        DateTime.now(),
      );

      tx.set(attemptRef, {
        'userId': user.uid,
        'name': learnerName,
        'email': user.email ?? '',
        'submitted': true,
        'score': r.rawScore,
        'maxScore': r.maxScore,
        'correctAnswers': r.correctAnswers,
        'answers': r.selectedAnswers,
        'startedAt': Timestamp.fromDate(r.startedAt),
        'submittedAt': Timestamp.fromDate(r.endedAt),
        'timeTakenSeconds': r.timeTaken.inSeconds,
      });

      tx.set(
        userRef,
        {
          'Points': FieldValue.increment(r.earnedPoints),
          'Quiz': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      // Public ranking fields only — never email/settings. Skip admins.
      if (!isAdmin) {
        tx.set(
          leaderboardRef,
          LeaderboardPublicWrite.quizSubmitPayload(
            uid: user.uid,
            displayName: learnerName,
            earnedPoints: r.earnedPoints,
            sameWeek: sameWeek,
          ),
          SetOptions(merge: true),
        );
      }
    });
    currentUserAttempt = r;
  }

  // ------------------------------------------------------ presentation

  /// Builds the info shown on the Weekly Test tab. Call only when [isLoaded].
  WeeklyTestInfo buildInfo(DateTime now) {
    final config = sessionConfig!;
    final opens = opensAt!;
    final closes = closesAt!;
    final attempt = currentUserAttempt;

    final used = attempt == null ? 0 : 1;
    final remaining = (allowedAttempts - used).clamp(0, allowedAttempts);

    final closedBody = attempt == null
        ? AppStrings.weeklyTestClosedNoResultBody
        : 'You scored ${attempt.displayScore}/${attempt.maxScore} '
        'and earned ${attempt.earnedPoints} points.';
    final closedTitle = attempt == null
        ? AppStrings.weeklyTestClosedNoResultTitle
        : AppStrings.weeklyTestClosedMessageTitle;

    return WeeklyTestInfo(
      title: config.title,
      description:
      description.isEmpty ? AppStrings.weeklyTestDescription : description,
      opensAt: opens,
      closesAt: closes,
      scheduleTitle: _formatDay(opens),
      scheduleSubtitle: 'Closes ${_formatDay(closes)}',
      durationTitle:
      '${config.duration.inMinutes} minutes · ${config.questions.length} questions',
      durationSubtitle: '${config.totalPoints} points · $level',
      attemptsAvailableLabel: remaining == 1
          ? '1 attempt available'
          : '$remaining attempts available',
      attemptsUsedLabel:
      '$used of $allowedAttempts attempt${allowedAttempts == 1 ? '' : 's'} used',
      lockedMessage: const WeeklyTestMessage(
        iconAsset: AppAssets.bell,
        title: AppStrings.weeklyTestLockedMessageTitle,
        body: AppStrings.weeklyTestLockedMessageBody,
      ),
      activeMessage: const WeeklyTestMessage(
        iconAsset: AppAssets.info,
        title: AppStrings.weeklyTestActiveMessageTitle,
        body: AppStrings.weeklyTestActiveMessageBody,
      ),
      closedMessage: WeeklyTestMessage(
        iconAsset: attempt == null ? AppAssets.circleCheck : AppAssets.trophy,
        title: closedTitle,
        body: closedBody,
      ),
      lockedButtonLabel: 'Available ${_formatShort(opens)}',
      activeButtonLabel: AppStrings.weeklyTestActiveButton,
      closedButtonLabel: AppStrings.weeklyTestClosedButton,
      endedAtLabel: '${closes.day} ${_months[closes.month - 1]} · '
          '${_formatTime(closes)}',
    );
  }

  static String _formatDay(DateTime dt) =>
      '${_weekdays[dt.weekday - 1]}, ${_months[dt.month - 1]} ${dt.day} · '
          '${_formatTime(dt)}';

  static String _formatShort(DateTime dt) =>
      '${_months[dt.month - 1]} ${dt.day} · ${_formatTime(dt)}';

  static String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }
}