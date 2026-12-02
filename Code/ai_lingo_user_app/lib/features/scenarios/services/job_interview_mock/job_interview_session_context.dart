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

  final List<String> education = [];
  final List<int> experienceYears = [];
  final List<String> skills = [];
  final List<String> projects = [];
  final List<String> strengths = [];
  final List<String> goals = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  int? get yearsExperience =>
      experienceYears.isEmpty ? null : experienceYears.last;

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
      case JobInterviewIntent.selfIntroduction:
        topic = JobInterviewTopic.introduction;
        awaiting = yearsExperience == null
            ? JobInterviewAwaiting.yearsExperience
            : JobInterviewAwaiting.projectDetails;
      case JobInterviewIntent.education:
        topic = JobInterviewTopic.education;
        awaiting = JobInterviewAwaiting.educationDetail;
      case JobInterviewIntent.experience:
        topic = JobInterviewTopic.experience;
        awaiting = yearsExperience == null
            ? JobInterviewAwaiting.yearsExperience
            : JobInterviewAwaiting.projectDetails;
      case JobInterviewIntent.skills:
        topic = JobInterviewTopic.skills;
        awaiting = JobInterviewAwaiting.skillExample;
      case JobInterviewIntent.projects:
        topic = JobInterviewTopic.projects;
        awaiting = JobInterviewAwaiting.none;
      case JobInterviewIntent.strengthsWeaknesses:
        topic = JobInterviewTopic.strengths;
        awaiting = JobInterviewAwaiting.strengthExample;
      case JobInterviewIntent.careerGoals:
        topic = JobInterviewTopic.goals;
        awaiting = JobInterviewAwaiting.careerGoalDetail;
      case JobInterviewIntent.salary:
      case JobInterviewIntent.availability:
        topic = JobInterviewTopic.practicalities;
        awaiting = JobInterviewAwaiting.none;
      case JobInterviewIntent.closingThanks:
      case JobInterviewIntent.askInterviewer:
        topic = JobInterviewTopic.closing;
        awaiting = JobInterviewAwaiting.none;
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

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
