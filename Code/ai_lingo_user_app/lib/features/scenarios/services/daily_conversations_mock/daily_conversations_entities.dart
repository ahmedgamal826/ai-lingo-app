class DailyConversationsEntities {
  const DailyConversationsEntities({
    this.mood,
    this.hobbies = const [],
    this.routines = const [],
    this.plans = const [],
    this.foodMentions = const [],
    this.weatherMention,
  });

  final String? mood;
  final List<String> hobbies;
  final List<String> routines;
  final List<String> plans;
  final List<String> foodMentions;
  final String? weatherMention;

  bool get hasAny =>
      mood != null ||
      hobbies.isNotEmpty ||
      routines.isNotEmpty ||
      plans.isNotEmpty ||
      foodMentions.isNotEmpty ||
      weatherMention != null;
}
