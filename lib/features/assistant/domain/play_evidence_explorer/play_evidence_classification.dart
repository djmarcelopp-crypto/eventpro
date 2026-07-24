/// FEATURE-015 — evidence classification (section-driven).
enum PlayEvidenceClassification {
  unclassified,
  fact,
  correlation,
  limitation;

  /// Badge label, or null when unclassified (no Fato/Correlação/Limitação chip).
  String? get badgeLabelPt => switch (this) {
    unclassified => null,
    fact => 'Fato',
    correlation => 'Correlação',
    limitation => 'Limitação',
  };

  /// Legacy label — empty for unclassified.
  String get labelPt => badgeLabelPt ?? '';

  /// Dedupe precedence: limitation > correlation > fact > unclassified.
  int get precedenceRank => switch (this) {
    limitation => 3,
    correlation => 2,
    fact => 1,
    unclassified => 0,
  };

  /// Display sort within a section (same as precedence).
  int get sortRank => precedenceRank;
}
