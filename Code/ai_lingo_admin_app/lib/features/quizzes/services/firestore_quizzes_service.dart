import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/quiz_models.dart';
import 'quizzes_service.dart';

/// Stores quizzes in Cloud Firestore.
///
/// quizzes/{quizId}
///   weekNumber, title, description, level, durationMinutes, allowedAttempts,
///   published, opensAt, closesAt, questionCount, totalPoints,
///   createdBy, createdAt, updatedAt
/// quizzes/{quizId}/questions/{questionId}
///   order, category, points, text, options, correctIndex
/// quizzes/{quizId}/attempts/{attemptId}   (written by the learner app)
///   userId, name, email, score, submitted, startedAt, submittedAt,
///   adjustedScore, adjustReason, adjustedBy, adjustedAt
///
/// The status (draft / scheduled / closed) is not stored: it comes from
/// `published` and `closesAt`, so nothing has to change it when time passes.
class FirestoreQuizzesService implements QuizzesService {
  FirestoreQuizzesService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const int targetQuestions = 20;

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  CollectionReference<Map<String, dynamic>> get _quizzes =>
      _db.collection('quizzes');

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  // ------------------------------------------------------------- helpers

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static int _millis(Object? value) =>
      value is Timestamp ? value.millisecondsSinceEpoch : 0;

  static DateTime? _dateTime(Object? value) =>
      value is Timestamp ? value.toDate() : null;

  /// "Week 47" -> 47
  static int _weekNumber(String week) =>
      int.tryParse(week.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  /// e.g. "Nov 20, 9:00 AM"
  static String _format(DateTime d) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    final period = d.hour < 12 ? 'AM' : 'PM';
    return '${_months[d.month - 1]} ${d.day}, $hour:$minute $period';
  }

  static String _summaryFor(Quiz quiz) {
    return switch (quiz.status) {
      QuizStatus.draft =>
      '${quiz.questionCount} of $targetQuestions questions ready',
      QuizStatus.scheduled =>
      '${quiz.questionCount} questions · ${quiz.durationMinutes} min · ${quiz.level}',
      QuizStatus.closed =>
      '${quiz.submissions} attempts · Average score ${quiz.averageScore}%',
    };
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Map<String, dynamic> _quizData(Quiz quiz) => {
    'weekNumber': _weekNumber(quiz.week),
    'title': quiz.title,
    'description': quiz.description,
    'level': quiz.level,
    'durationMinutes': quiz.durationMinutes,
    'allowedAttempts': quiz.attempts,
  };

  Future<void> _checkWeekIsFree(Quiz quiz, {String? exceptId}) async {
    final snap = await _quizzes
        .where('weekNumber', isEqualTo: _weekNumber(quiz.week))
        .get();
    final taken = snap.docs.any((d) => d.id != exceptId);
    if (taken) throw StateError('${quiz.week} already exists');
  }

  /// Recomputes question count and total points of a quiz.
  Future<void> _refreshCounts(String quizId) async {
    final snap = await _quizzes.doc(quizId).collection('questions').get();
    final points = snap.docs.fold<int>(
      0,
          (sum, d) => sum + _int(d.data()['points']),
    );
    await _quizzes.doc(quizId).update({
      'questionCount': snap.size,
      'totalPoints': points,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _deleteCollection(
      CollectionReference<Map<String, dynamic>> collection,
      ) async {
    final snap = await collection.get();
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = _db.batch();
      for (final doc in snap.docs.skip(i).take(400)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  // ------------------------------------------------------------- mapping

  Future<Quiz> _quizFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) async {
    final d = doc.data() ?? const <String, dynamic>{};
    final published = d['published'] as bool? ?? false;
    final opens = _millis(d['opensAt']);
    final closes = _millis(d['closesAt']);
    final now = DateTime.now().millisecondsSinceEpoch;

    final status = !published
        ? QuizStatus.draft
        : (closes > 0 && closes < now
        ? QuizStatus.closed
        : QuizStatus.scheduled);

    var submissions = 0;
    var averageScore = 0;
    var completionRate = 0;
    if (status == QuizStatus.closed) {
      final stats = await _attemptStats(doc.reference);
      submissions = stats.submissions;
      averageScore = stats.average;
      completionRate = stats.completion;
    }

    final quiz = Quiz(
      id: doc.id,
      week: 'Week ${_int(d['weekNumber'])}',
      title: d['title'] as String? ?? '',
      status: status,
      schedule: opens > 0 && closes > 0
          ? '${_format(DateTime.fromMillisecondsSinceEpoch(opens))} – '
          '${_format(DateTime.fromMillisecondsSinceEpoch(closes))}'
          : 'No schedule set',
      summary: '',
      description: d['description'] as String? ?? '',
      level: d['level'] as String? ?? 'B1',
      durationMinutes: _int(d['durationMinutes']),
      attempts: d['allowedAttempts'] is num ? _int(d['allowedAttempts']) : 1,
      questionCount: _int(d['questionCount']),
      totalPoints: _int(d['totalPoints']),
      submissions: submissions,
      averageScore: averageScore,
      completionRate: completionRate,
      opensAt: opens,
      closesAt: closes,
    );
    return quiz.copyWith(summary: _summaryFor(quiz));
  }

  Future<_AttemptStats> _attemptStats(
      DocumentReference<Map<String, dynamic>> quiz,
      ) async {
    final snap = await quiz.collection('attempts').get();
    if (snap.docs.isEmpty) return const _AttemptStats(0, 0, 0);

    final submitted = snap.docs
        .where((d) => d.data()['submitted'] == true)
        .toList();
    if (submitted.isEmpty) return const _AttemptStats(0, 0, 0);

    final total = submitted.fold<int>(0, (sum, d) {
      final data = d.data();
      final adjusted = data['adjustedScore'];
      return sum + (adjusted is num ? adjusted.toInt() : _int(data['score']));
    });
    return _AttemptStats(
      submitted.length,
      (total / submitted.length).round(),
      (submitted.length * 100 / snap.docs.length).round(),
    );
  }

  QuizQuestion _questionFromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      int number,
      int total,
      ) {
    final d = doc.data();
    final rawOptions = d['options'];
    return QuizQuestion(
      id: doc.id,
      number: number,
      total: total,
      category: d['category'] as String? ?? 'Grammar',
      points: _int(d['points']),
      text: d['text'] as String? ?? '',
      options: rawOptions is List
          ? [for (final o in rawOptions) '$o']
          : const <String>[],
      correctIndex: d['correctIndex'] is num ? _int(d['correctIndex']) : -1,
    );
  }

  QuizLearnerResult _resultFromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final d = doc.data();
    final name = d['name'] as String? ?? '';
    final score = _int(d['score']);
    final adjusted = d['adjustedScore'];
    final finalScore = adjusted is num ? adjusted.toInt() : score;

    final started = _dateTime(d['startedAt']);
    final submitted = _dateTime(d['submittedAt']);
    final spent = started != null && submitted != null
        ? submitted.difference(started)
        : Duration.zero;
    final minutes = spent.inMinutes.toString().padLeft(2, '0');
    final seconds = (spent.inSeconds % 60).toString().padLeft(2, '0');

    return QuizLearnerResult(
      name: name,
      email: d['email'] as String? ?? '',
      initials: _initials(name),
      score: finalScore,
      time: '$minutes:$seconds',
      submittedOn: submitted == null
          ? ''
          : '${_months[submitted.month - 1]} ${submitted.day}',
      adjustment: finalScore - score,
      reason: d['adjustReason'] as String? ?? '',
    );
  }

  /// The latest submitted attempt of every learner (matched by email).
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _latestPerLearner(
      QuerySnapshot<Map<String, dynamic>> snap,
      ) {
    final byEmail = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    for (final doc in snap.docs) {
      final email = doc.data()['email'] as String? ?? doc.id;
      final current = byEmail[email];
      if (current == null ||
          _millis(doc.data()['submittedAt']) >
              _millis(current.data()['submittedAt'])) {
        byEmail[email] = doc;
      }
    }
    return byEmail.values.toList();
  }

  // ----------------------------------------------------------------- API

  @override
  Future<List<Quiz>> getQuizzes() async {
    try {
      final snap = await _quizzes
          .orderBy('weekNumber', descending: true)
          .get()
          .timeout(const Duration(seconds: 15));
      debugPrint('QUIZZES: loaded ${snap.docs.length} docs');
      return await Future.wait(snap.docs.map(_quizFromDoc));
    } catch (e, st) {
      debugPrint('QUIZZES LOAD ERROR: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<Quiz> createQuiz(Quiz quiz) async {
    await _checkWeekIsFree(quiz);
    final ref = _quizzes.doc();
    await ref.set({
      ..._quizData(quiz),
      'published': false,
      'opensAt': null,
      'closesAt': null,
      'questionCount': 0,
      'totalPoints': 0,
      'createdBy': _uid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return _quizFromDoc(await ref.get());
  }

  @override
  Future<void> updateQuiz(Quiz quiz) async {
    await _checkWeekIsFree(quiz, exceptId: quiz.id);
    await _quizzes.doc(quiz.id).update({
      ..._quizData(quiz),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteQuiz(String quizId) async {
    final ref = _quizzes.doc(quizId);
    await _deleteCollection(ref.collection('questions'));
    await _deleteCollection(ref.collection('attempts'));
    await ref.delete();
  }

  @override
  Future<List<QuizQuestion>> getQuestions(String quizId) async {
    final snap = await _quizzes
        .doc(quizId)
        .collection('questions')
        .orderBy('order')
        .get();
    final docs = snap.docs;
    return [
      for (var i = 0; i < docs.length; i++)
        _questionFromDoc(docs[i], i + 1, docs.length),
    ];
  }

  @override
  Future<QuizQuestion> saveQuestion(
      String quizId,
      QuizQuestion question,
      ) async {
    final collection = _quizzes.doc(quizId).collection('questions');
    final data = <String, dynamic>{
      'category': question.category,
      'points': question.points,
      'text': question.text,
      'options': question.options,
      'correctIndex': question.correctIndex,
    };

    final DocumentReference<Map<String, dynamic>> ref;
    if (question.id.isEmpty) {
      ref = collection.doc();
      final last = await collection
          .orderBy('order', descending: true)
          .limit(1)
          .get();
      final order = last.docs.isEmpty
          ? 1
          : _int(last.docs.first.data()['order']) + 1;
      await ref.set({...data, 'order': order});
    } else {
      ref = collection.doc(question.id);
      await ref.update(data);
    }

    await _refreshCounts(quizId);
    final questions = await getQuestions(quizId);
    return questions.firstWhere((q) => q.id == ref.id);
  }

  @override
  Future<void> deleteQuestion(String quizId, String questionId) async {
    await _quizzes
        .doc(quizId)
        .collection('questions')
        .doc(questionId)
        .delete();
    await _refreshCounts(quizId);
  }

  @override
  Future<void> publishQuiz(
      String quizId,
      DateTime opens,
      DateTime closes,
      ) async {
    final quizRef = _quizzes.doc(quizId);
    await quizRef.update({
      'published': true,
      'opensAt': Timestamp.fromDate(opens),
      'closesAt': Timestamp.fromDate(closes),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    try {
      final quizSnapshot = await quizRef.get();
      final quizTitle = (quizSnapshot.data()?['title'] as String?) ?? 'New quiz';
      final users = await _db.collection('users').get();
      for (var offset = 0; offset < users.docs.length; offset += 450) {
        final batch = _db.batch();
        for (final learner in users.docs.skip(offset).take(450)) {
          final notification = learner.reference.collection('notifications').doc();
          batch.set(notification, {
            'title': 'New quiz added',
            'body': 'The admin added "$quizTitle" on ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}.',
            'type': 'quiz',
            'relatedId': quizId,
            'status': 'published',
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
    } catch (_) {
      // Publishing remains successful if learner notification writes are blocked.
    }
  }

  @override
  Future<List<QuizLearnerResult>> getResults(String quizId) async {
    final snap = await _quizzes
        .doc(quizId)
        .collection('attempts')
        .where('submitted', isEqualTo: true)
        .get();
    final results = _latestPerLearner(snap).map(_resultFromDoc).toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return results;
  }

  @override
  Future<void> saveResult(String quizId, QuizLearnerResult result) async {
    final snap = await _quizzes
        .doc(quizId)
        .collection('attempts')
        .where('email', isEqualTo: result.email)
        .get();
    final latest = _latestPerLearner(snap);
    if (latest.isEmpty) {
      throw StateError('No attempt found for ${result.email}');
    }
    await latest.first.reference.update({
      'adjustedScore': result.isAdjusted ? result.score : FieldValue.delete(),
      'adjustReason': result.reason,
      'adjustedBy': _uid,
      'adjustedAt': FieldValue.serverTimestamp(),
    });
  }
}

class _AttemptStats {
  const _AttemptStats(this.submissions, this.average, this.completion);

  final int submissions;
  final int average;
  final int completion;
}