import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'job_interview_entities.dart';
import 'job_interview_intents.dart';

enum JobInterviewTopic {
  none,
  introduction,
  education,
  experience,
  skills,
  projects,
  strengths,
  goals,
  practicalities,
  closing,
}

enum JobInterviewAwaiting {
  none,
  yearsExperience,
  projectDetails,
  skillExample,
  strengthExample,
  educationDetail,
  careerGoalDetail,
}

class JobInterviewSessionContext {
  JobInterviewTopic topic = JobInterviewTopic.none;
  JobInterviewAwaiting awaiting = JobInterviewAwaiting.none;
  JobInterviewIntent? lastIntent;
  String? currentQuestionHint;

  /// Question the AI just asked that expects a short contextual answer.
  SmartMockPendingQuestion? pendingQuestion;

  /// Pending question resolved by the latest affirmation / rejection.
  SmartMockPendingQuestion? lastResolvedPending;

  SmartMockPolarity lastPolarity = SmartMockPolarity.none;

  final List<String> education = [];
  final List<int> experienceYears = [];
  final List<String> skills = [];
  final Set<String> confirmedSkills = {};
  final List<String> projects = [];
  final List<String> strengths = [];
  final List<String> goals = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  int? get yearsExperience =>
      experienceYears.isEmpty ? null : experienceYears.last;

  void setPending(SmartMockPendingQuestion question) {
    pendingQuestion = question;
  }

  void clearPending() {
    pendingQuestion = null;
  }

  void applyTurn({
    required JobInterviewIntent intent,
    required JobInterviewEntities entities,
    required String rawMessage,
  }) {
    turnCount++;
    lastIntent = intent;
    if (intent == JobInterviewIntent.unknown ||
        intent == JobInterviewIntent.clarification ||
        intent == JobInterviewIntent.greeting ||
        intent == JobInterviewIntent.gratitude) {
      return;
    }

    if (entities.education != null) _add(education, entities.education!);
    if (entities.yearsExperience != null &&
        !experienceYears.contains(entities.yearsExperience)) {
      experienceYears.add(entities.yearsExperience!);
    }
    for (final value in entities.skills) {
      _add(skills, value);
    }
    for (final value in entities.projects) {
      _add(projects, value);
    }
    for (final value in entities.strengths) {
      _add(strengths, value);
    }
    for (final value in entities.careerGoals) {
      _add(goals, value);
    }

    switch (intent) {
      case JobInterviewIntent.affirmation:
      case JobInterviewIntent.rejection:
        lastResolvedPending = pendingQuestion;
        lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
        if (intent == JobInterviewIntent.affirmation &&
            pendingQuestion?.id == 'skill_confirm') {
          final skill = pendingQuestion?.entityHint;
          if (skill != null && skill.isNotEmpty) {
            confirmedSkills.add(skill);
            _add(skills, skill);
          }
          topic = JobInterviewTopic.skills;
          awaiting = JobInterviewAwaiting.skillExample;
        }
        if (intent == JobInterviewIntent.rejection &&
            pendingQuestion?.id == 'skill_confirm') {
          topic = JobInterviewTopic.skills;
          awaiting = JobInterviewAwaiting.none;
        }
        pendingQuestion = null;
      case JobInterviewIntent.selfIntroduction:
        topic = JobInterviewTopic.introduction;
        awaiting = yearsExperience == null
            ? JobInterviewAwaiting.yearsExperience
            : JobInterviewAwaiting.projectDetails;
        _clearResolvedPolarity();
      case JobInterviewIntent.education:
        topic = JobInterviewTopic.education;
        awaiting = JobInterviewAwaiting.educationDetail;
        _clearResolvedPolarity();
      case JobInterviewIntent.experience:
        topic = JobInterviewTopic.experience;
        awaiting = yearsExperience == null
            ? JobInterviewAwaiting.yearsExperience
            : JobInterviewAwaiting.projectDetails;
        _clearResolvedPolarity();
      case JobInterviewIntent.skills:
        topic = JobInterviewTopic.skills;
        awaiting = JobInterviewAwaiting.skillExample;
        _clearResolvedPolarity();
      case JobInterviewIntent.projects:
        topic = JobInterviewTopic.projects;
        awaiting = JobInterviewAwaiting.none;
        _clearResolvedPolarity();
      case JobInterviewIntent.strengthsWeaknesses:
        topic = JobInterviewTopic.strengths;
        awaiting = JobInterviewAwaiting.strengthExample;
        _clearResolvedPolarity();
      case JobInterviewIntent.careerGoals:
        topic = JobInterviewTopic.goals;
        awaiting = JobInterviewAwaiting.careerGoalDetail;
        _clearResolvedPolarity();
      case JobInterviewIntent.salary:
      case JobInterviewIntent.availability:
        topic = JobInterviewTopic.practicalities;
        awaiting = JobInterviewAwaiting.none;
        _clearResolvedPolarity();
      case JobInterviewIntent.closingThanks:
      case JobInterviewIntent.askInterviewer:
        topic = JobInterviewTopic.closing;
        awaiting = JobInterviewAwaiting.none;
        _clearResolvedPolarity();
      case JobInterviewIntent.greeting:
      case JobInterviewIntent.whyThisJob:
      case JobInterviewIntent.whyHireYou:
      case JobInterviewIntent.challenges:
      case JobInterviewIntent.teamwork:
      case JobInterviewIntent.leadership:
      case JobInterviewIntent.pressure:
      case JobInterviewIntent.gratitude:
      case JobInterviewIntent.clarification:
      case JobInterviewIntent.unknown:
        break;
    }
  }

  void _clearResolvedPolarity() {
    lastResolvedPending = null;
    lastPolarity = SmartMockPolarity.none;
  }

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
