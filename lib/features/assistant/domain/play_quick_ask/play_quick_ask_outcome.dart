/// Outcome of one quick Agenda search typed in the compact box.
///
/// The box is only a fast entry point into the Agenda: it either answers with
/// the real read (already executed) or hands the turn over to the full DJ PRO
/// AI screen. It never mutates the ERP, never opens a conversation and never
/// becomes a second brain.
class PlayQuickAskOutcome {
  const PlayQuickAskOutcome.answer(String this.answer)
    : forwardsToAssistant = false;

  const PlayQuickAskOutcome.forwardsToAssistant()
    : answer = null,
      forwardsToAssistant = true;

  /// Compact answer, already composed from the real query result.
  final String? answer;

  /// True when the sentence is beyond a quick Agenda search — another module,
  /// ambiguous, a write action, a disabled capability or a failed read — and
  /// the full DJ PRO AI screen must take over.
  final bool forwardsToAssistant;

  bool get isAnswered =>
      !forwardsToAssistant && (answer?.trim().isNotEmpty ?? false);

  @override
  String toString() => forwardsToAssistant
      ? 'PlayQuickAskOutcome.forwardsToAssistant()'
      : 'PlayQuickAskOutcome.answer($answer)';
}
