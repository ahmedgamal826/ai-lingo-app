class MeetingNewPeopleEntities {
  const MeetingNewPeopleEntities({
    this.name,
    this.interests = const [],
    this.hobbies = const [],
    this.education,
    this.work,
    this.places = const [],
    this.activities = const [],
  });

  final String? name;
  final List<String> interests;
  final List<String> hobbies;
  final String? education;
  final String? work;
  final List<String> places;
  final List<String> activities;

  bool get hasAny =>
      name != null ||
      interests.isNotEmpty ||
      hobbies.isNotEmpty ||
      education != null ||
      work != null ||
      places.isNotEmpty ||
      activities.isNotEmpty;
}
