/// FEATURE-016 — evidence support level (not statistical confidence).
enum PlayDecisionBriefCoverage {
  supported,
  partiallySupported,
  unsupported;

  String get labelPt => switch (this) {
    supported => 'Suportado',
    partiallySupported => 'Parcialmente suportado',
    unsupported => 'Sem suporte de evidência',
  };
}
