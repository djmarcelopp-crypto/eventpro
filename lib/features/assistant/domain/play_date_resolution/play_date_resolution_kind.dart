/// Kind of date resolution produced for a PLAY turn.
enum PlayDateResolutionKind {
  none,
  single,
  window;

  String get labelPt => switch (this) {
    PlayDateResolutionKind.none => 'Sem data',
    PlayDateResolutionKind.single => 'Data única',
    PlayDateResolutionKind.window => 'Período',
  };
}
