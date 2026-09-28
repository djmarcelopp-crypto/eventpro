/// CP-2 — the safe, already-decided context a positioning reply may cite.
///
/// The pipeline builds it **only** when the previous turn really presented an
/// empty window ("e amanhã?" → nothing on the agenda). The reply can then say
/// "amanhã está tranquilo" without asserting something that was never shown:
/// the composer never derives availability on its own, and when no such context
/// exists the positioning answer stays neutral instead of guessing.
class PlayPositioningContext {
  const PlayPositioningContext({required this.windowLabel});

  /// Human window the conversation is about, e.g. `amanhã` or `hoje`.
  final String windowLabel;

  bool get isEmpty => windowLabel.trim().isEmpty;
}
