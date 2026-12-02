import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'job_interview_entities.dart';
import 'job_interview_knowledge.dart';

class JobInterviewEntityExtractor {
  const JobInterviewEntityExtractor();

  JobInterviewEntities extract(String rawMessage) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    final skills = _listed(text, [
      ...JobInterviewKnowledge.technicalSkills,
      ...JobInterviewKnowledge.softSkills,
    ]);
    final titles = _listed(text, JobInterviewKnowledge.jobTitles);
    final strengths = <String>[];
    final weaknesses = <String>[];
    if (text.contains('strength') || text.contains('good at')) {
      strengths.add(rawMessage.trim());
    }
    if (text.contains('weakness') || text.contains('improve')) {
      weaknesses.add(rawMessage.trim());
    }

    final education =
        SmartMockTextNormalizer.containsAny(
          text,
          JobInterviewKnowledge.educationWords,
        )
        ? rawMessage.trim()
        : null;
    final degreeMatch = RegExp(
      r'\b(bachelor(?: s)?|master(?: s)?|phd|diploma|degree)\b',
    ).firstMatch(text);
    final majorMatch = RegExp(
      r'\b(?:major(?:ed)? in|degree in|studied)\s+([a-z]+(?:\s+[a-z]+){0,3})',
    ).firstMatch(text);
    final project =
        SmartMockTextNormalizer.containsAny(
          text,
          JobInterviewKnowledge.projectCues,
        )
        ? <String>[rawMessage.trim()]
        : const <String>[];
    final goals =
        SmartMockTextNormalizer.containsAny(
          text,
          JobInterviewKnowledge.careerGoalCues,
        )
        ? <String>[rawMessage.trim()]
        : const <String>[];

    return JobInterviewEntities(
      yearsExperience: _years(text),
      education: education,
      degree: degreeMatch?.group(1),
      major: majorMatch?.group(1),
      jobTitles: titles,
      skills: skills,
      projects: project,
      strengths: strengths,
      weaknesses: weaknesses,
      careerGoals: goals,
      rawHighlights: text.isEmpty ? const [] : [rawMessage.trim()],
    );
  }

  int? _years(String text) {
    final number = RegExp(
      r'\b(\d{1,2})\s*(?:\+?\s*)?(?:years?|yrs?)\b',
    ).firstMatch(text);
    if (number != null) return int.tryParse(number.group(1)!);

    final words = JobInterviewKnowledge.wordNumbers.keys.join('|');
    final word = RegExp('\\b($words)\\s+(?:years?|yrs?)\\b').firstMatch(text);
    if (word != null) return JobInterviewKnowledge.wordNumbers[word.group(1)];
    return null;
  }

  List<String> _listed(String text, Iterable<String> vocabulary) {
    final found = <String>[];
    for (final item in vocabulary) {
      if (RegExp('\\b${RegExp.escape(item)}\\b').hasMatch(text)) {
        found.add(item);
      }
    }
    return found;
  }
}
