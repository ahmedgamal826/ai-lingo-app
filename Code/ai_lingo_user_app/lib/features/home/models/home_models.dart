/// Lightweight presentation models for Home.
class ScenarioSuggestion {
  const ScenarioSuggestion({
    required this.title,
    required this.meta,
    required this.iconAsset,
  });

  final String title;
  final String meta;
  final String iconAsset;
}

class SavedWordPreview {
  const SavedWordPreview({
    required this.word,
    required this.definition,
    this.id,
    this.phonetic = '',
    this.example = '',
    this.isFavorite = true,
    this.isEmpty = false,
  });

  factory SavedWordPreview.empty() {
    return const SavedWordPreview(
      word: 'No saved words yet',
      definition: 'Save a word from Vocabulary to see it here.',
      isEmpty: true,
      isFavorite: false,
    );
  }

  final String? id;
  final String word;
  final String definition;
  final String phonetic;
  final String example;
  final bool isFavorite;
  final bool isEmpty;
}

class LearningStat {
  const LearningStat({required this.value, required this.label});

  final String value;
  final String label;
}
