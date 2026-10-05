/// FASE 1 — generic, intent-agnostic operational memory of a conversation.
///
/// The previous implementation kept slot-filling **exclusive to the Agenda**
/// (`PlayAgendaActionSession`). This type generalizes it: any write flow
/// (`create_event`, `create_quote`, `update_client`, …) can register a pending
/// tool call, accumulate its slots across turns, and be committed only after an
/// explicit confirmation. It is deliberately free of domain knowledge.
class AgentIntentMemory {
  /// Wire name of the tool the conversation is currently trying to complete
  /// (`create_event`). Null when there is no open intent.
  String? activeIntent;

  /// Slots already collected for [activeIntent], keyed by parameter name.
  Map<String, Object?> slots = {};

  /// A write call waiting for the user's confirmation. Kept apart from
  /// [slots] because it is the exact payload that will be committed.
  String? pendingToolName;
  Map<String, Object?> pendingArguments = {};
  bool awaitingConfirmation = false;

  /// The question shown to the user when the flow still needs information.
  String? pendingQuestion;
  List<String> missingSlots = [];

  bool get hasOpenIntent => activeIntent != null;

  bool get hasPendingWrite => pendingToolName != null;

  void beginIntent(String toolName) {
    if (activeIntent == toolName) return;
    activeIntent = toolName;
    slots = {};
  }

  /// Merges newly extracted slots. A value the user just said always wins, so
  /// "hoje às 11" + "na escola" accumulate and a correction overrides.
  void mergeSlots(Map<String, Object?> values) {
    for (final entry in values.entries) {
      final value = entry.value;
      if (value == null) continue;
      if (value is String && value.trim().isEmpty) continue;
      slots[entry.key] = value;
    }
  }

  /// Registers the write waiting for confirmation, together with the exact
  /// arguments that will be committed.
  void rememberPending({
    required String toolName,
    required Map<String, Object?> arguments,
    required String confirmationText,
    List<String> missingSlots = const [],
  }) {
    activeIntent = toolName;
    pendingToolName = toolName;
    pendingArguments = Map<String, Object?>.from(arguments);
    awaitingConfirmation = true;
    pendingQuestion = confirmationText;
    this.missingSlots = List<String>.from(missingSlots);
  }

  /// Registers a flow that still needs information (no confirmation yet).
  void rememberMissing({
    required String toolName,
    required Map<String, Object?> arguments,
    required String question,
    required List<String> missing,
  }) {
    activeIntent = toolName;
    pendingToolName = toolName;
    pendingArguments = Map<String, Object?>.from(arguments);
    awaitingConfirmation = false;
    pendingQuestion = question;
    missingSlots = List<String>.from(missing);
  }

  /// Drops the pending write but keeps nothing else.
  void clearPending() {
    pendingToolName = null;
    pendingArguments = {};
    awaitingConfirmation = false;
    pendingQuestion = null;
    missingSlots = [];
  }

  /// Full reset (new conversation, explicit "deixa pra lá").
  void clear() {
    activeIntent = null;
    slots = {};
    clearPending();
  }

  Map<String, Object?> toSnapshot() => {
    'activeIntent': activeIntent,
    'slotKeys': slots.keys.toList()..sort(),
    'hasPendingWrite': hasPendingWrite,
    'awaitingConfirmation': awaitingConfirmation,
    'missingSlots': missingSlots,
  };
}
