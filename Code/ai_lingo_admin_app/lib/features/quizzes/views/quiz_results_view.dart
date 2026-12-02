import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/theme/app_colors.dart';
import '../models/quiz_models.dart';
import '../viewmodels/quizzes_cubit.dart';
import '../widgets/quiz_learner_result_tile.dart';
import '../widgets/quiz_metric_tile.dart';
import '../widgets/quiz_scaffold.dart';
import '../widgets/quiz_svg_icon.dart';
import '../widgets/quiz_text_field.dart';
import 'quiz_adjust_score_view.dart';

/// Test Results: metrics, search, and the learner list.
/// Learners are loaded from, and adjusted scores saved to, local storage.
class QuizResultsView extends StatefulWidget {
  const QuizResultsView({super.key, required this.week, required this.title});

  /// e.g. "Week 46"
  final String week;

  /// e.g. "Everyday English"
  final String title;

  @override
  State<QuizResultsView> createState() => _QuizResultsViewState();
}

class _QuizResultsViewState extends State<QuizResultsView> {
  final TextEditingController _search = TextEditingController();
  Quiz? _quiz;
  List<QuizLearnerResult> _learners = const [];
  bool _loading = true;
  bool _descending = true;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load() async {
    final cubit = context.read<QuizzesCubit>();
    final quiz = cubit.quizByWeek(widget.week, widget.title);
    if (quiz == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final learners = await cubit.getResults(quiz.id);
      if (!mounted) return;
      setState(() {
        _quiz = quiz;
        _learners = learners;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _quiz = quiz;
        _loading = false;
      });
      _toast('Could not load the results.');
    }
  }

  List<QuizLearnerResult> get _visible {
    final query = _search.text.trim().toLowerCase();
    final list = _learners.where((l) {
      return query.isEmpty ||
          l.name.toLowerCase().contains(query) ||
          l.email.toLowerCase().contains(query);
    }).toList();
    list.sort(
          (a, b) =>
      _descending ? b.score.compareTo(a.score) : a.score.compareTo(b.score),
    );
    return list;
  }

  Future<void> _adjust(QuizLearnerResult learner) async {
    final cubit = context.read<QuizzesCubit>();
    final quiz = _quiz;
    final updated = await Navigator.of(context).push<QuizLearnerResult>(
      MaterialPageRoute<QuizLearnerResult>(
        builder: (_) => QuizAdjustScoreView(
          week: widget.week,
          title: widget.title,
          learner: learner,
        ),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _learners = [
        for (final l in _learners) l.email == updated.email ? updated : l,
      ];
    });
    if (quiz == null) return;
    try {
      await cubit.saveResult(quiz.id, updated);
    } catch (_) {
      if (mounted) _toast('Could not save the new score.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle =
        '${widget.week.toUpperCase()} · ${widget.title.toUpperCase()}';

    if (_loading) {
      return QuizScaffold(
        title: 'Test Results',
        subtitle: subtitle,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final quiz = _quiz;
    final visible = _visible;

    return QuizScaffold(
      title: 'Test Results',
      subtitle: subtitle,
      trailing: IconButton(
        // TODO: export results (not in this batch).
        onPressed: () {},
        icon: QuizSvgIcon('download', size: 22.w, color: AppColors.primary),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
        children: [
          Row(
            children: [
              Expanded(
                child: QuizMetricTile(
                  value: '${quiz?.submissions ?? 0}',
                  label: 'Submissions',
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: QuizMetricTile(
                  value: '${quiz?.averageScore ?? 0}%',
                  label: 'Average',
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: QuizMetricTile(
                  value: '${quiz?.completionRate ?? 0}%',
                  label: 'Completion',
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          QuizTextField(
            label: 'Search learners',
            controller: _search,
            hint: 'Enter name or email',
            suffixIconName: 'search',
          ),
          SizedBox(height: 20.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Learner results',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _descending = !_descending),
                child: Text(
                  'Score ${_descending ? '↓' : '↑'}',
                  style: TextStyle(
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          if (visible.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.h),
              child: Center(
                child: Text(
                  _learners.isEmpty
                      ? 'No results yet.'
                      : 'No learners match your search.',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            )
          else
            for (final learner in visible)
              Padding(
                padding: EdgeInsets.only(bottom: 10.h),
                child: QuizLearnerResultTile(
                  learner: learner,
                  onEdit: () => _adjust(learner),
                ),
              ),
          SizedBox(height: 8.h),
          Text(
            'Tap the edit icon to review and manually adjust a score. Every change is saved in the audit log.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9.sp, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}