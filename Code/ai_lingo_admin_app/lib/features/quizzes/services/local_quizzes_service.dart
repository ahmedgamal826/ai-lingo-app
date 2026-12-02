import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/quiz_models.dart';
import 'quizzes_service.dart';

/// Stores quizzes, questions and learner results as one JSON string in
/// SharedPreferences. The first run starts from sample data.
///
/// It is a singleton, and every operation runs one after the other, so two
/// calls can never overwrite each other.
class LocalQuizzesService implements QuizzesService {
  LocalQuizzesService._();

  static final LocalQuizzesService _instance = LocalQuizzesService._();

  factory LocalQuizzesService() => _instance;

  static const String _key = 'quizzes_data_v1';
  static const int targetQuestions = 20;

  static const List<String> _categories = [
    'Grammar',
    'Vocabulary',
    'Expressions',
  ];

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<QuizLearnerResult> _sampleLearners = [
    QuizLearnerResult(
      name: 'Sofia Rivera',
      email: 'sofia.rivera@university.edu',
      initials: 'SR',
      score: 100,
      time: '12:08',
    ),
    QuizLearnerResult(
      name: 'Liam Parker',
      email: 'liam.parker@university.edu',
      initials: 'LP',
      score: 98,
      time: '13:42',
    ),
    QuizLearnerResult(
      name: 'Olivia Brown',
      email: 'olivia.brown@university.edu',
      initials: 'OB',
      score: 96,
      time: '15:21',
    ),
    QuizLearnerResult(
      name: 'Alex Carter',
      email: 'alex.carter@university.edu',
      initials: 'AC',
      score: 90,
      time: '14:32',
      adjustment: 5,
      reason:
      'Question 8: Answer key reviewed. Learner selected the correct past simple sentence. Awarded 5 points.',
    ),
    QuizLearnerResult(
      name: 'Mia Chen',
      email: 'mia.chen@university.edu',
      initials: 'MC',
      score: 88,
      time: '17:03',
    ),
    QuizLearnerResult(
      name: 'Ethan Brooks',
      email: 'ethan.brooks@university.edu',
      initials: 'EB',
      score: 85,
      time: '16:40',
    ),
  ];

  Future<void> _queue = Future<void>.value();

  // ------------------------------------------------------------- storage

  Future<T> _run<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<_Store> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        return _Store.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // Corrupted value: start again from the sample data.
      }
    }
    final seed = _seed();
    await prefs.setString(_key, jsonEncode(seed.toJson()));
    return seed;
  }

  Future<void> _write(_Store store) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(store.toJson()));
  }

  Future<T> _mutate<T>(T Function(_Store s) action) {
    return _run(() async {
      final store = await _read();
      final result = action(store);
      await _write(store);
      return result;
    });
  }

  // ---------------------------------------------------------------- seed

  static _Store _seed() {
    final s = _Store(nextId: 100, quizzes: [], questions: {}, results: {});
    _addSeed(
      s,
      const Quiz(
        id: 'quiz-47',
        week: 'Week 47',
        title: 'Travel with Confidence',
        status: QuizStatus.scheduled,
        schedule: 'Nov 20, 9:00 AM – Nov 22, 8:00 PM',
        summary: '',
        description:
        'Practical English for airports, hotels, and exploring new places.',
        level: 'B1',
      ),
      20,
    );
    _addSeed(
      s,
      const Quiz(
        id: 'quiz-46',
        week: 'Week 46',
        title: 'Everyday English',
        status: QuizStatus.closed,
        schedule: 'Nov 13, 9:00 AM – Nov 15, 8:00 PM',
        summary: '',
        description:
        'Grammar, vocabulary, and expressions for real-life conversations.',
        level: 'B1',
        submissions: 182,
        averageScore: 78,
        completionRate: 96,
      ),
      20,
      results: _sampleLearners,
    );
    _addSeed(
      s,
      const Quiz(
        id: 'quiz-45',
        week: 'Week 45',
        title: 'The World of Work',
        status: QuizStatus.closed,
        schedule: 'Nov 6, 9:00 AM – Nov 8, 8:00 PM',
        summary: '',
        description: 'Vocabulary and phrases for the workplace.',
        level: 'B1',
        submissions: 174,
        averageScore: 81,
        completionRate: 94,
      ),
      20,
      results: _sampleLearners,
    );
    _addSeed(
      s,
      const Quiz(
        id: 'quiz-48',
        week: 'Week 48',
        title: 'Connect & Converse',
        status: QuizStatus.draft,
        schedule: 'No schedule set',
        summary: '',
        description: 'Everyday conversation practice.',
        level: 'B1',
      ),
      12,
    );
    return s;
  }

  static void _addSeed(
      _Store s,
      Quiz quiz,
      int questionCount, {
        List<QuizLearnerResult> results = const [],
      }) {
    s.quizzes.add(quiz);
    s.questions[quiz.id] = [
      for (var n = 1; n <= questionCount; n++)
        _sampleQuestion(quiz.id, n, questionCount),
    ];
    s.results[quiz.id] = List<QuizLearnerResult>.of(results);
    _refresh(s, quiz.id);
  }

  static QuizQuestion _sampleQuestion(String quizId, int n, int total) {
    final id = '$quizId-q$n';
    if (n == 1) {
      return QuizQuestion(
        id: id,
        number: n,
        total: total,
        category: 'Expressions',
        points: 5,
        text: 'Which is the most polite way to make a hotel reservation?',
        options: const [
          'I want room.',
          "I'd like to book a room, please.",
          'Give me room now.',
          'I booking room.',
        ],
        correctIndex: 1,
      );
    }
    if (n == 8) {
      return QuizQuestion(
        id: id,
        number: n,
        total: total,
        category: 'Grammar',
        points: 5,
        text: 'Choose the sentence that correctly describes a past experience.',
        options: const [
          'I have visited London last year.',
          'I visited London last year.',
          'I visit London last year.',
          'I had visit London last year.',
        ],
        correctIndex: 1,
      );
    }
    return QuizQuestion(
      id: id,
      number: n,
      total: total,
      category: _categories[n % 3],
      points: 5,
      text: 'Sample question $n: choose the correct answer.',
      options: [
        'Option A for question $n',
        'Option B for question $n',
        'Option C for question $n',
        'Option D for question $n',
      ],
      correctIndex: n % 4,
    );
  }

  // ------------------------------------------------------------- helpers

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

  /// Recomputes question count, total points and the list summary of a quiz.
  static void _refresh(_Store s, String quizId) {
    final i = s.quizzes.indexWhere((q) => q.id == quizId);
    if (i < 0) return;
    final questions = s.questions[quizId] ?? const <QuizQuestion>[];
    var quiz = s.quizzes[i].copyWith(
      questionCount: questions.length,
      totalPoints: questions.fold<int>(0, (sum, q) => sum + q.points),
    );
    quiz = quiz.copyWith(summary: _summaryFor(quiz));
    s.quizzes[i] = quiz;
  }

  static void _renumber(_Store s, String quizId) {
    final list = s.questions[quizId];
    if (list == null) return;
    for (var i = 0; i < list.length; i++) {
      list[i] = list[i].copyWith(number: i + 1, total: list.length);
    }
  }

  static void _checkWeekIsFree(_Store s, Quiz quiz) {
    final taken = s.quizzes.any((q) => q.week == quiz.week && q.id != quiz.id);
    if (taken) throw StateError('${quiz.week} already exists');
  }

  /// e.g. "Nov 20, 9:00 AM"
  static String _format(DateTime d) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    final period = d.hour < 12 ? 'AM' : 'PM';
    return '${_months[d.month - 1]} ${d.day}, $hour:$minute $period';
  }

  // ----------------------------------------------------------------- API

  @override
  Future<List<Quiz>> getQuizzes() {
    return _run(() async => List<Quiz>.of((await _read()).quizzes));
  }

  @override
  Future<Quiz> createQuiz(Quiz quiz) {
    return _mutate<Quiz>((s) {
      _checkWeekIsFree(s, quiz);
      final id = 'quiz-${s.nextId++}';
      s.quizzes.insert(0, quiz.copyWith(id: id));
      s.questions[id] = [];
      s.results[id] = [];
      _refresh(s, id);
      return s.quizzes.firstWhere((q) => q.id == id);
    });
  }

  @override
  Future<void> updateQuiz(Quiz quiz) {
    return _mutate<void>((s) {
      final i = s.quizzes.indexWhere((q) => q.id == quiz.id);
      if (i < 0) throw StateError('Quiz not found');
      _checkWeekIsFree(s, quiz);
      s.quizzes[i] = quiz;
      _refresh(s, quiz.id);
    });
  }

  @override
  Future<void> deleteQuiz(String quizId) {
    return _mutate<void>((s) {
      s.quizzes.removeWhere((q) => q.id == quizId);
      s.questions.remove(quizId);
      s.results.remove(quizId);
    });
  }

  @override
  Future<List<QuizQuestion>> getQuestions(String quizId) {
    return _run(() async {
      final s = await _read();
      return List<QuizQuestion>.of(s.questions[quizId] ?? const []);
    });
  }

  @override
  Future<QuizQuestion> saveQuestion(String quizId, QuizQuestion question) {
    return _mutate<QuizQuestion>((s) {
      final list = s.questions.putIfAbsent(quizId, () => []);
      final id = question.id.isEmpty ? '$quizId-q${s.nextId++}' : question.id;
      final saved = question.copyWith(id: id);
      final i = list.indexWhere((q) => q.id == id);
      if (i < 0) {
        list.add(saved);
      } else {
        list[i] = saved;
      }
      _renumber(s, quizId);
      _refresh(s, quizId);
      return list.firstWhere((q) => q.id == id);
    });
  }

  @override
  Future<void> deleteQuestion(String quizId, String questionId) {
    return _mutate<void>((s) {
      s.questions[quizId]?.removeWhere((q) => q.id == questionId);
      _renumber(s, quizId);
      _refresh(s, quizId);
    });
  }

  @override
  Future<void> publishQuiz(String quizId, DateTime opens, DateTime closes) {
    return _mutate<void>((s) {
      final i = s.quizzes.indexWhere((q) => q.id == quizId);
      if (i < 0) throw StateError('Quiz not found');
      final status = closes.isBefore(DateTime.now())
          ? QuizStatus.closed
          : QuizStatus.scheduled;
      s.quizzes[i] = s.quizzes[i].copyWith(
        status: status,
        schedule: '${_format(opens)} – ${_format(closes)}',
        opensAt: opens.millisecondsSinceEpoch,
        closesAt: closes.millisecondsSinceEpoch,
      );
      _refresh(s, quizId);
    });
  }

  @override
  Future<List<QuizLearnerResult>> getResults(String quizId) {
    return _run(() async {
      final s = await _read();
      return List<QuizLearnerResult>.of(s.results[quizId] ?? const []);
    });
  }

  @override
  Future<void> saveResult(String quizId, QuizLearnerResult result) {
    return _mutate<void>((s) {
      final list = s.results.putIfAbsent(quizId, () => []);
      final i = list.indexWhere((r) => r.email == result.email);
      if (i < 0) {
        list.add(result);
      } else {
        list[i] = result;
      }
    });
  }
}

/// Everything the Quizzes feature stores, in one object.
class _Store {
  _Store({
    required this.nextId,
    required this.quizzes,
    required this.questions,
    required this.results,
  });

  int nextId;
  final List<Quiz> quizzes;
  final Map<String, List<QuizQuestion>> questions;
  final Map<String, List<QuizLearnerResult>> results;

  Map<String, dynamic> toJson() => {
    'nextId': nextId,
    'quizzes': [for (final q in quizzes) q.toJson()],
    'questions': {
      for (final e in questions.entries)
        e.key: [for (final q in e.value) q.toJson()],
    },
    'results': {
      for (final e in results.entries)
        e.key: [for (final r in e.value) r.toJson()],
    },
  };

  factory _Store.fromJson(Map<String, dynamic> json) {
    final questions = <String, List<QuizQuestion>>{};
    final rawQuestions = json['questions'];
    if (rawQuestions is Map) {
      rawQuestions.forEach((key, value) {
        questions['$key'] = [
          for (final item in value as List)
            QuizQuestion.fromJson(item as Map<String, dynamic>),
        ];
      });
    }

    final results = <String, List<QuizLearnerResult>>{};
    final rawResults = json['results'];
    if (rawResults is Map) {
      rawResults.forEach((key, value) {
        results['$key'] = [
          for (final item in value as List)
            QuizLearnerResult.fromJson(item as Map<String, dynamic>),
        ];
      });
    }

    return _Store(
      nextId: (json['nextId'] as num?)?.toInt() ?? 100,
      quizzes: [
        for (final item in (json['quizzes'] as List? ?? const []))
          Quiz.fromJson(item as Map<String, dynamic>),
      ],
      questions: questions,
      results: results,
    );
  }
}