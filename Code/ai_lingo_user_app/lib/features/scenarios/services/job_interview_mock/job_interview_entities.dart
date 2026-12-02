class JobInterviewEntities {
  const JobInterviewEntities({
    this.yearsExperience,
    this.education,
    this.degree,
    this.major,
    this.jobTitles = const [],
    this.skills = const [],
    this.projects = const [],
    this.strengths = const [],
    this.weaknesses = const [],
    this.careerGoals = const [],
    this.rawHighlights = const [],
  });

  final int? yearsExperience;
  final String? education;
  final String? degree;
  final String? major;
  final List<String> jobTitles;
  final List<String> skills;
  final List<String> projects;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> careerGoals;
  final List<String> rawHighlights;

  bool get hasAny =>
      yearsExperience != null ||
      education != null ||
      degree != null ||
      major != null ||
      jobTitles.isNotEmpty ||
      skills.isNotEmpty ||
      projects.isNotEmpty ||
      strengths.isNotEmpty ||
      weaknesses.isNotEmpty ||
      careerGoals.isNotEmpty;
}
