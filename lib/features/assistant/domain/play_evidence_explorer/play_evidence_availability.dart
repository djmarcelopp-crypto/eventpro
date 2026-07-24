/// FEATURE-015 — separate evidence vs link availability.
enum PlayEvidenceAvailability {
  available,
  unavailable;

  String get labelPt => switch (this) {
    available => 'Disponível',
    unavailable => 'Indisponível',
  };
}

enum PlayEvidenceLinkAvailability {
  available,
  unavailable;

  String get labelPt => switch (this) {
    available => 'Link disponível',
    unavailable => 'Sem navegação',
  };
}
