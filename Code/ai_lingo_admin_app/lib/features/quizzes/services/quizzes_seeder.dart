import 'package:cloud_firestore/cloud_firestore.dart';

/// Fills Firestore with sample quizzes (see lib/seed_quizzes.dart).
/// Safe to run again: it uses fixed ids, so it only rewrites the same docs.
class QuizzesSeeder {
  QuizzesSeeder._();

  static const List<String> _categories = [
    'Grammar',
    'Vocabulary',
    'Expressions',
  ];

  static const String _reason =
      'Question 8: Answer key reviewed. Learner selected the correct past simple sentence. Awarded 5 points.';

  /// name, email, score, seconds spent, adjusted score (null = not adjusted)
  static const List<(String, String, int, int, int?)> _learners = [
    ('Sofia Rivera', 'sofia.rivera@university.edu', 100, 728, null),
    ('Liam Parker', 'liam.parker@university.edu', 98, 822, null),
    ('Olivia Brown', 'olivia.brown@university.edu', 96, 921, null),
    ('Alex Carter', 'alex.carter@university.edu', 85, 872, 90),
    ('Mia Chen', 'mia.chen@university.edu', 88, 1023, null),
    ('Ethan Brooks', 'ethan.brooks@university.edu', 85, 1000, null),
  ];

  static Future<void> seed(FirebaseFirestore db) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 9);
    const day = Duration(days: 1);
    const window = Duration(days: 2, hours: 11);

    await _quiz(
      db,
      id: 'quiz-45',
      week: 45,
      title: 'The World of Work',
      description: 'Vocabulary and phrases for the workplace.',
      questionCount: 20,
      published: true,
      opens: today.subtract(day * 24),
      closes: today.subtract(day * 24).add(window),
      withAttempts: true,
    );
    await _quiz(
      db,
      id: 'quiz-46',
      week: 46,
      title: 'Everyday English',
      description:
      'Grammar, vocabulary, and expressions for real-life conversations.',
      questionCount: 20,
      published: true,
      opens: today.subtract(day * 17),
      closes: today.subtract(day * 17).add(window),
      withAttempts: true,
    );
    await _quiz(
      db,
      id: 'quiz-47',
      week: 47,
      title: 'Travel with Confidence',
      description:
      'Practical English for airports, hotels, and exploring new places.',
      questionCount: 20,
      published: true,
      opens: today.add(day * 2),
      closes: today.add(day * 2).add(window),
    );
    await _quiz(
      db,
      id: 'quiz-48',
      week: 48,
      title: 'Connect & Converse',
      description: 'Everyday conversation practice.',
      questionCount: 12,
      published: false,
    );
  }

  static Future<void> _quiz(
      FirebaseFirestore db, {
        required String id,
        required int week,
        required String title,
        required String description,
        required int questionCount,
        required bool published,
        DateTime? opens,
        DateTime? closes,
        bool withAttempts = false,
      }) async {
    final ref = db.collection('quizzes').doc(id);
    final batch = db.batch();

    batch.set(ref, {
      'weekNumber': week,
      'title': title,
      'description': description,
      'level': 'B1',
      'durationMinutes': 20,
      'allowedAttempts': 1,
      'published': published,
      'opensAt': opens == null ? null : Timestamp.fromDate(opens),
      'closesAt': closes == null ? null : Timestamp.fromDate(closes),
      'questionCount': questionCount,
      'totalPoints': questionCount * 5,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    for (var n = 1; n <= questionCount; n++) {
      batch.set(ref.collection('questions').doc('q$n'), _question(n));
    }

    if (withAttempts && closes != null) {
      for (var i = 0; i < _learners.length; i++) {
        final l = _learners[i];
        final submittedAt = closes.subtract(Duration(hours: 3 + i));
        batch.set(ref.collection('attempts').doc('seed-$id-$i'), {
          'userId': 'seed-user-$i',
          'name': l.$1,
          'email': l.$2,
          'score': l.$3,
          'submitted': true,
          'startedAt': Timestamp.fromDate(
            submittedAt.subtract(Duration(seconds: l.$4)),
          ),
          'submittedAt': Timestamp.fromDate(submittedAt),
          if (l.$5 != null) ...{
            'adjustedScore': l.$5,
            'adjustReason': _reason,
          },
        });
      }
    }

    await batch.commit();
  }

  static Map<String, dynamic> _question(int n) {
    if (n == 1) {
      return {
        'order': 1,
        'category': 'Expressions',
        'points': 5,
        'text': 'Which is the most polite way to make a hotel reservation?',
        'options': [
          'I want room.',
          "I'd like to book a room, please.",
          'Give me room now.',
          'I booking room.',
        ],
        'correctIndex': 1,
      };
    }
    if (n == 8) {
      return {
        'order': 8,
        'category': 'Grammar',
        'points': 5,
        'text': 'Choose the sentence that correctly describes a past experience.',
        'options': [
          'I have visited London last year.',
          'I visited London last year.',
          'I visit London last year.',
          'I had visit London last year.',
        ],
        'correctIndex': 1,
      };
    }
    return {
      'order': n,
      'category': _categories[n % 3],
      'points': 5,
      'text': 'Sample question $n: choose the correct answer.',
      'options': [
        'Option A for question $n',
        'Option B for question $n',
        'Option C for question $n',
        'Option D for question $n',
      ],
      'correctIndex': n % 4,
    };
  }
}