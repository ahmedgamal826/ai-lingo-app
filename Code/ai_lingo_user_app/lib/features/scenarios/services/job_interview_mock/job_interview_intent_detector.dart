import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'job_interview_entities.dart';
import 'job_interview_intents.dart';
import 'job_interview_knowledge.dart';
import 'job_interview_session_context.dart';

class JobInterviewIntentDetector {
  const JobInterviewIntentDetector();

  JobInterviewIntent detect({
    required String rawMessage,
    required JobInterviewEntities entities,
    required JobInterviewSessionContext context,
  }) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    if (SmartMockTextNormalizer.isLowSignal(rawMessage)) {
      return JobInterviewIntent.unknown;
    }

    // Resolve pending AI questions before isolated keyword matching.
    final pending = context.pendingQuestion;
    if (pending != null) {
      if (pending.expected == SmartMockExpectedAnswer.yesNo ||
          pending.expected == SmartMockExpectedAnswer.choice) {
        final polarity = SmartMockDialogue.polarityOf(rawMessage);
        if (polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return JobInterviewIntent.affirmation;
        }
        if (polarity == SmartMockPolarity.negative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return JobInterviewIntent.rejection;
        }
      }
    }

    if (_isGibberish(text, entities)) {
      return JobInterviewIntent.unknown;
    }
    if (_has(text, JobInterviewKnowledge.gratitude)) {
      return JobInterviewIntent.gratitude;
    }
    if (_has(text, JobInterviewKnowledge.clarificationCues)) {
      return JobInterviewIntent.clarification;
    }
    if (text.split(' ').length <= 4 &&
        _has(text, JobInterviewKnowledge.greetings)) {
      return JobInterviewIntent.greeting;
    }
    if (_has(text, JobInterviewKnowledge.salaryCues)) {
      return JobInterviewIntent.salary;
    }
    if (_has(text, JobInterviewKnowledge.availabilityCues)) {
      return JobInterviewIntent.availability;
    }
    if (_has(text, JobInterviewKnowledge.leadershipCues)) {
      return JobInterviewIntent.leadership;
    }
    if (_has(text, JobInterviewKnowledge.teamworkCues)) {
      return JobInterviewIntent.teamwork;
    }
    if (_has(text, JobInterviewKnowledge.pressureCues)) {
      return JobInterviewIntent.pressure;
    }
    if (_has(text, JobInterviewKnowledge.challengeCues)) {
      return JobInterviewIntent.challenges;
    }
    if (_has(text, JobInterviewKnowledge.whyThisJobCues)) {
      return JobInterviewIntent.whyThisJob;
    }
    if (_has(text, JobInterviewKnowledge.whyHireYouCues)) {
      return JobInterviewIntent.whyHireYou;
    }
    if (_has(text, JobInterviewKnowledge.strengthCues)) {
      return JobInterviewIntent.strengthsWeaknesses;
    }
    if (_has(text, JobInterviewKnowledge.careerGoalCues)) {
      return JobInterviewIntent.careerGoals;
    }
    if (entities.education != null ||
        _has(text, JobInterviewKnowledge.educationCues)) {
      return JobInterviewIntent.education;
    }
    final hasExperienceSignal =
        entities.yearsExperience != null ||
        _has(text, JobInterviewKnowledge.experienceCues) ||
        (entities.jobTitles.isNotEmpty &&
            _has(text, const [
              'i work',
              'work as',
              'looking job',
              'i looking',
            ]));
    if (!hasExperienceSignal &&
        (entities.skills.isNotEmpty ||
            _has(text, JobInterviewKnowledge.skillCues))) {
      return JobInterviewIntent.skills;
    }
    if (entities.projects.isNotEmpty ||
        _has(text, JobInterviewKnowledge.projectCues)) {
      return JobInterviewIntent.projects;
    }
    if (hasExperienceSignal ||
        (context.awaiting == JobInterviewAwaiting.yearsExperience &&
            entities.yearsExperience != null)) {
      return JobInterviewIntent.experience;
    }
    if (_has(text, JobInterviewKnowledge.introductionCues)) {
      return JobInterviewIntent.selfIntroduction;
    }
    if (_has(text, JobInterviewKnowledge.askInterviewerCues)) {
      return JobInterviewIntent.askInterviewer;
    }
    if (_has(text, JobInterviewKnowledge.closingCues)) {
      return JobInterviewIntent.closingThanks;
    }

    switch (context.awaiting) {
      case JobInterviewAwaiting.yearsExperience:
        if (entities.yearsExperience != null) {
          return JobInterviewIntent.experience;
        }
      case JobInterviewAwaiting.projectDetails:
        if (text.split(' ').length >= 3) {
          return JobInterviewIntent.projects;
        }
      case JobInterviewAwaiting.skillExample:
        if (text.split(' ').length >= 3) {
          return JobInterviewIntent.skills;
        }
      case JobInterviewAwaiting.strengthExample:
        if (text.split(' ').length >= 3) {
          return JobInterviewIntent.strengthsWeaknesses;
        }
      case JobInterviewAwaiting.educationDetail:
        if (text.split(' ').length >= 2) {
          return JobInterviewIntent.education;
        }
      case JobInterviewAwaiting.careerGoalDetail:
        if (text.split(' ').length >= 3) {
          return JobInterviewIntent.careerGoals;
        }
      case JobInterviewAwaiting.none:
        break;
    }
    return JobInterviewIntent.unknown;
  }

  bool _has(String text, Iterable<String> cues) =>
      SmartMockTextNormalizer.containsAny(text, cues);

  bool _isGibberish(String text, JobInterviewEntities entities) {
    if (text.isEmpty) return true;
    final words = text.split(' ');
    final known = <String>{
      ...JobInterviewKnowledge.greetings,
      ...JobInterviewKnowledge.technicalSkills,
      ...JobInterviewKnowledge.softSkills,
      ...JobInterviewKnowledge.educationWords,
      ...JobInterviewKnowledge.jobTitles,
      ...JobInterviewKnowledge.wordNumbers.keys,
      'i',
      'a',
      'an',
      'am',
      'is',
      'are',
      'as',
      'at',
      'in',
      'of',
      'to',
      'for',
      'the',
      'my',
      'me',
      'we',
      'with',
      'and',
      'or',
      'years',
      'year',
      'yes',
      'no',
      'yeah',
      'yep',
      'nope',
      'sure',
      'ok',
      'okay',
    };
    final hasLongVowelless = words.any(
      (word) => word.length >= 4 && !RegExp(r'[aeiouy]').hasMatch(word),
    );
    if (hasLongVowelless) return true;
    if (text.length <= 4 &&
        !RegExp(r'[aeiouy]').hasMatch(text) &&
        !known.contains(text)) {
      return true;
    }
    if (words.length == 1 &&
        !known.contains(text) &&
        !entities.hasAny &&
        (RegExp(r'(.)\1{2,}').hasMatch(text) ||
            RegExp(r'[^aeiouy]{3,}').hasMatch(text))) {
      return true;
    }
    return false;
  }
}
