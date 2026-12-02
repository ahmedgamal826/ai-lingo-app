enum SmartMockComplexity { a1, a2, b1, b2, c1, c2 }

class SmartMockLevel {
  SmartMockLevel._();

  static SmartMockComplexity fromLabel(String? levelLabel) {
    final label = (levelLabel ?? '').toLowerCase();
    if (label.contains('a1') || label.contains('beginner')) {
      return SmartMockComplexity.a1;
    }
    if (label.contains('a2') || label.contains('elementary')) {
      return SmartMockComplexity.a2;
    }
    if (label.contains('b2') || label.contains('upper')) {
      return SmartMockComplexity.b2;
    }
    if (label.contains('c1')) return SmartMockComplexity.c1;
    if (label.contains('c2') || label.contains('advanced')) {
      return SmartMockComplexity.c2;
    }
    return SmartMockComplexity.b1;
  }
}
