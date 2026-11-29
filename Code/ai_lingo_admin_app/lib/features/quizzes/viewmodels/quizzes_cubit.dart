import 'package:flutter_bloc/flutter_bloc.dart';

import '../../dashboard/models/dashboard_models.dart';
import '../../dashboard/services/dashboard_service.dart';
import '../models/quiz_models.dart';
import '../services/quizzes_service.dart';
import 'quizzes_state.dart';

class QuizzesCubit extends Cubit<QuizzesState> {
  /// [activityLog] is optional: when given, important actions (publish,
  /// delete, score change) also appear in the dashboard's "Recent activities".
  QuizzesCubit(this._service, {DashboardService? activityLog})
      : _activityLog = activityLog,
        super(const QuizzesState());

  final QuizzesService _service;
  final DashboardService? _activityLog;

  Future<void> load() async {
    emit(state.copyWith(status: QuizzesStatus.loading));
    try {
      final quizzes = await _service.getQuizzes();
      if (isClosed) return;
      emit(QuizzesState(status: QuizzesStatus.success, quizzes: quizzes));
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: QuizzesStatus.failure,
          errorMessage: 'Could not load quizzes. Please try again.',
        ),
      );
    }
  }

  /// Reloads the list silently (no loading spinner).
  Future<void> _refresh() async {
    final quizzes = await _service.getQuizzes();
    if (isClosed) return;
    emit(QuizzesState(status: QuizzesStatus.success, quizzes: quizzes));
  }

  /// Logging must never break the action that triggered it.
  Future<void> _log(DashboardActivity activity) async {
    try {
      await _activityLog?.addActivity(activity);
    } catch (_) {}
  }

  Quiz? quizById(String id) {
    for (final quiz in state.quizzes) {
      if (quiz.id == id) return quiz;
    }
    return null;
  }

  /// Finds a quiz from the week and title the screens pass around.
  /// The service guarantees that a week is used only once.
  Quiz? quizByWeek(String week, String title) {
    Quiz? sameWeek;
    for (final quiz in state.quizzes) {
      if (quiz.week != week) continue;
      if (quiz.title == title) return quiz;
      sameWeek ??= quiz;
    }
    return sameWeek;
  }

  // ------------------------------------------------------------- quizzes

  Future<Quiz> createQuiz(Quiz quiz) async {
    final created = await _service.createQuiz(quiz);
    await _refresh();
    return created;
  }

  Future<void> updateQuiz(Quiz quiz) async {
    await _service.updateQuiz(quiz);
    await _refresh();
  }

  Future<void> deleteQuiz(String quizId) async {
    final quiz = quizById(quizId);
    await _service.deleteQuiz(quizId);
    await _refresh();
    if (quiz != null) {
      await _log(
        DashboardActivity(
          title: '${quiz.week} quiz deleted',
          subtitle: quiz.title,
          iconName: 'trash-2',
        ),
      );
    }
  }

  Future<void> publishQuiz(
      String quizId,
      DateTime opens,
      DateTime closes,
      ) async {
    await _service.publishQuiz(quizId, opens, closes);
    await _refresh();
    final quiz = quizById(quizId);
    if (quiz != null) {
      await _log(
        DashboardActivity(
          title: '${quiz.week} test scheduled',
          subtitle: quiz.title,
          iconName: 'calendar-check',
          type: DashboardActivity.typeQuiz,
          targetId: quizId,
        ),
      );
    }
  }

  // ----------------------------------------------------------- questions

  Future<List<QuizQuestion>> getQuestions(String quizId) =>
      _service.getQuestions(quizId);

  Future<QuizQuestion> saveQuestion(
      String quizId,
      QuizQuestion question,
      ) async {
    final saved = await _service.saveQuestion(quizId, question);
    await _refresh();
    return saved;
  }

  Future<void> deleteQuestion(String quizId, String questionId) async {
    await _service.deleteQuestion(quizId, questionId);
    await _refresh();
  }

  // ------------------------------------------------------------- results

  Future<List<QuizLearnerResult>> getResults(String quizId) =>
      _service.getResults(quizId);

  Future<void> saveResult(String quizId, QuizLearnerResult result) async {
    await _service.saveResult(quizId, result);
    final quiz = quizById(quizId);
    await _log(
      DashboardActivity(
        title: 'Score adjusted for ${result.name}',
        subtitle: '${quiz?.week ?? 'Quiz'} · now ${result.score}/100',
        iconName: 'clipboard-check',
        type: DashboardActivity.typeQuiz,
        targetId: quizId,
      ),
    );
  }
}