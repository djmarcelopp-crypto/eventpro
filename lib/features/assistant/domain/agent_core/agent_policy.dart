/// FASE 1 — safety policy of the Agent Core loop.
///
/// The reasoner decides intent and picks the tool; this policy is the
/// deterministic authority over **how far** the loop may go and whether a write
/// may run without an explicit human confirmation.
class AgentPolicy {
  const AgentPolicy({this.maxSteps = 6, this.autoConfirmWrites = false});

  /// Maximum reasoner↔tool iterations before the loop stops safely.
  final int maxSteps;

  /// When false (default and the only production value) every write is staged
  /// and requires the user's confirmation before execution.
  final bool autoConfirmWrites;
}
