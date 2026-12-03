import '../../models/conversation_models.dart';
import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_level.dart';
import 'job_interview_entities.dart';
import 'job_interview_intents.dart';
import 'job_interview_session_context.dart';

class JobInterviewResponseGenerator {
  const JobInterviewResponseGenerator();

  String generate({
    required JobInterviewIntent intent,
    required JobInterviewEntities entities,
    required JobInterviewSessionContext context,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final level = SmartMockLevel.fromLabel(levelLabel);
    final simple =
        level == SmartMockComplexity.a1 || level == SmartMockComplexity.a2;
    switch (intent) {
      case JobInterviewIntent.greeting:
        return simple
            ? 'Hello. Please tell me about yourself.'
            : 'Hello, and welcome. Could you start by telling me a little about yourself?';
      case JobInterviewIntent.selfIntroduction:
        return context.yearsExperience == null
            ? _question(
                context,
                'experience-years',
                simple
                    ? 'How many years have you worked?'
                    : 'Thank you. How many years of relevant experience do you have?',
              )
            : _projectQuestion(context, simple);
      case JobInterviewIntent.experience:
        if (context.yearsExperience == null) {
          return _question(
            context,
            'experience-years',
            simple
                ? 'How many years have you worked?'
                : 'Could you tell me how many years of relevant experience you have?',
          );
        }
        return _projectQuestion(context, simple);
      case JobInterviewIntent.skills:
        return _skillsReply(entities, context, simple);
      case JobInterviewIntent.projects:
        return _question(
          context,
          'project-result',
          simple
              ? 'What was your part in the project?'
              : 'What was your contribution to that project, and what result did it achieve?',
        );
      case JobInterviewIntent.education:
        return _question(
          context,
          'education-relevance',
          simple
              ? 'Good. What did you learn there?'
              : 'How has your education prepared you for this role?',
        );
      case JobInterviewIntent.strengthsWeaknesses:
        return _question(
          context,
          'strength-example',
          simple
              ? 'Can you give an example?'
              : 'Could you share a brief example that demonstrates that strength or shows how you are improving?',
        );
      case JobInterviewIntent.careerGoals:
        return _question(
          context,
          'goal-detail',
          simple
              ? 'What do you want to learn next?'
              : 'What steps are you taking now to move toward that career goal?',
        );
      case JobInterviewIntent.whyThisJob:
        return simple
            ? 'Please explain what you like about this job.'
            : 'What about this role and organization matches your interests and experience?';
      case JobInterviewIntent.whyHireYou:
        return simple
            ? 'What can you bring to this job?'
            : 'Which skills and results make you a strong fit for this position?';
      case JobInterviewIntent.challenges:
        return simple
            ? 'What did you do, and what happened?'
            : 'Please describe the situation, the action you took, and the result.';
      case JobInterviewIntent.teamwork:
        return simple
            ? 'Tell me about working with a team.'
            : 'Could you describe a time you collaborated with a team to reach a shared goal?';
      case JobInterviewIntent.leadership:
        return simple
            ? 'How did you help your team?'
            : 'How did you guide the team, and what outcome did your leadership produce?';
      case JobInterviewIntent.pressure:
        return simple
            ? 'How do you work under pressure?'
            : 'How do you prioritize your work when deadlines and pressure increase?';
      case JobInterviewIntent.salary:
        return simple
            ? 'You can give a fair salary range for the role.'
            : 'A strong answer gives a researched, flexible range based on the role and total compensation.';
      case JobInterviewIntent.availability:
        return simple
            ? 'Please state when you can start.'
            : 'Please state your realistic start date and any notice period clearly.';
      case JobInterviewIntent.askInterviewer:
        return simple
            ? 'Yes. You can ask about the team or the next steps.'
            : 'Of course. Questions about the team, role expectations, and next steps are all appropriate.';
      case JobInterviewIntent.closingThanks:
        return simple
            ? 'Thank you for your time.'
            : 'Thank you for the conversation. It was good to learn more about your background.';
      case JobInterviewIntent.gratitude:
        return simple
            ? 'You are welcome.'
            : 'You’re welcome. Thank you for your thoughtful answers.';
      case JobInterviewIntent.affirmation:
        return _affirmationReply(context, simple);
      case JobInterviewIntent.rejection:
        return _rejectionReply(context, simple);
      case JobInterviewIntent.clarification:
      case JobInterviewIntent.unknown:
        return _contextualClarification(context, simple);
    }
  }

  String _skillsReply(
    JobInterviewEntities entities,
    JobInterviewSessionContext context,
    bool simple,
  ) {
    final skill = entities.skills.isNotEmpty
        ? entities.skills.first
        : (context.skills.isNotEmpty ? context.skills.last : null);

    if (skill != null && !context.confirmedSkills.contains(skill)) {
      context.setPending(
        SmartMockPendingQuestion(
          id: 'skill_confirm',
          expected: SmartMockExpectedAnswer.yesNo,
          entityHint: skill,
        ),
      );
      return _question(
        context,
        'skill-confirm-$skill',
        simple
            ? 'Have you worked with $skill before?'
            : 'Have you worked with $skill before in a project or role?',
      );
    }

    final confirmed = skill ?? 'that skill';
    return _question(
      context,
      'skill-example-$confirmed',
      simple
          ? 'Good. How did you use $confirmed?'
          : 'That is useful experience. Could you give me a specific example of how you used $confirmed?',
    );
  }

  String _affirmationReply(JobInterviewSessionContext context, bool simple) {
    final pending = context.lastResolvedPending;
    if (pending?.id == 'skill_confirm') {
      final skill = pending?.entityHint ?? 'that skill';
      context.awaiting = JobInterviewAwaiting.skillExample;
      return _question(
        context,
        'skill-example-$skill',
        simple
            ? 'Great. Can you give an example, or say how long?'
            : 'Excellent. Could you share a brief example, or how long you have used $skill?',
      );
    }
    return simple
        ? 'Thank you. Please continue.'
        : 'Thank you. Please tell me a little more about that.';
  }

  String _rejectionReply(JobInterviewSessionContext context, bool simple) {
    final pending = context.lastResolvedPending;
    if (pending?.id == 'skill_confirm') {
      return simple
          ? 'Okay. Which skills do you have?'
          : 'No problem. Which skills would you say are your strongest for this role?';
    }
    return simple
        ? 'Okay. What would you like to talk about?'
        : 'Understood. What part of your background would you like to cover instead?';
  }

  String _contextualClarification(
    JobInterviewSessionContext context,
    bool simple,
  ) {
    final pending = context.pendingQuestion;
    if (pending?.id == 'skill_confirm') {
      final skill = pending?.entityHint ?? 'that skill';
      return simple
          ? 'Have you worked with $skill before?'
          : 'Just to confirm — have you worked with $skill before?';
    }
    return simple
        ? 'I did not understand. Tell me about your work experience.'
        : 'I didn’t quite understand that. Could you tell me a little more about your experience?';
  }

  String _projectQuestion(JobInterviewSessionContext context, bool simple) {
    return _question(
      context,
      'experience-project',
      simple
          ? 'Good. What apps or projects did you work on?'
          : 'Thanks. What types of apps or projects did you work on, and what was your role?',
    );
  }

  String _question(JobInterviewSessionContext context, String id, String text) {
    if (!context.askedQuestionIds.add(id)) {
      context.currentQuestionHint = null;
      return 'Thank you. I have noted that.';
    }
    context.currentQuestionHint = id;
    return text;
  }
}
