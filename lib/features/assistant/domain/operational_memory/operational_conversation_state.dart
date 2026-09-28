import '../play_module_query/play_module.dart';

/// C5.10 — deterministic operational conversation state for the active PLAY
/// session.
///
/// Holds the *facts of the previous turn* plus a single outstanding pending
/// authorization/confirmation. It is never produced by the LLM: every field is
/// written deterministically by the pipeline after a turn and consumed before
/// the next turn. Session-only, never persists, never grants implicit
/// authorization by itself (see [pendingAuthorization]).
class OperationalConversationState {
  const OperationalConversationState({
    this.currentTopic,
    this.currentTopicLabel,
    this.currentModule,
    this.currentIntentTypeName,
    this.currentEntityKind,
    this.currentEntityLabel,
    this.currentDateFrom,
    this.currentDateTo,
    this.currentDateLabel,
    this.pendingAuthorization = false,
    this.pendingActionLabel,
    this.pendingModule,
    this.pendingQuestion,
    this.pendingSourceText,
    this.pendingIntentTypeName,
    this.pendingSourceTurn,
    this.pendingDateFrom,
    this.pendingDateTo,
    this.pendingDateLabel,
    this.lastQueryText,
    this.lastQueryResultKind,
    this.lastAssistantTurn,
    this.lastUserTurn,
  });

  /// Short human subject of the current topic, e.g. `agenda`, `orçamento`.
  final String? currentTopic;

  /// Noun used when rewriting entity continuations, e.g. `orçamento`.
  final String? currentTopicLabel;

  /// Module of the current operational topic (from the C3 plan).
  final PlayModule? currentModule;

  /// Intent type name of the last classified turn.
  final String? currentIntentTypeName;

  /// Entity kind name (`client`, `event`, `proposal`) of the current anchor.
  final String? currentEntityKind;

  /// Entity label of the current anchor (allowlisted, from Context Memory).
  final String? currentEntityLabel;

  final DateTime? currentDateFrom;
  final DateTime? currentDateTo;
  final String? currentDateLabel;

  // --- single outstanding pending authorization ----------------------------
  /// True when the assistant asked for authorization and the user has not
  /// answered yet. Nothing is executed from this flag alone.
  final bool pendingAuthorization;

  /// Deterministic label of the authorized action, e.g. `consultar Agenda`.
  final String? pendingActionLabel;

  /// Module the pending query would read, when identifiable.
  final PlayModule? pendingModule;

  /// Original user question that triggered the pending authorization.
  final String? pendingQuestion;

  /// Original user text used to re-execute the plan after authorization.
  final String? pendingSourceText;

  /// Intent name of the pending turn, used to reclassify deterministically.
  final String? pendingIntentTypeName;

  /// Turn sequence (pipeline `_seq`) that created this pendency. The current
  /// pendency is always the *latest* relevant turn — old pendencies are never
  /// reused as authority over a newer operational turn.
  final int? pendingSourceTurn;

  final DateTime? pendingDateFrom;
  final DateTime? pendingDateTo;
  final String? pendingDateLabel;

  // --- last turn facts (auditable, deterministic) ---------------------------
  final String? lastQueryText;
  final String? lastQueryResultKind;
  final String? lastAssistantTurn;
  final String? lastUserTurn;

  bool get hasPending => pendingAuthorization;

  OperationalConversationState copyWith({
    String? currentTopic,
    String? currentTopicLabel,
    PlayModule? currentModule,
    String? currentIntentTypeName,
    String? currentEntityKind,
    String? currentEntityLabel,
    DateTime? currentDateFrom,
    DateTime? currentDateTo,
    String? currentDateLabel,
    bool? pendingAuthorization,
    String? pendingActionLabel,
    PlayModule? pendingModule,
    String? pendingQuestion,
    String? pendingSourceText,
    String? pendingIntentTypeName,
    int? pendingSourceTurn,
    DateTime? pendingDateFrom,
    DateTime? pendingDateTo,
    String? pendingDateLabel,
    String? lastQueryText,
    String? lastQueryResultKind,
    String? lastAssistantTurn,
    String? lastUserTurn,
  }) {
    return OperationalConversationState(
      currentTopic: currentTopic ?? this.currentTopic,
      currentTopicLabel: currentTopicLabel ?? this.currentTopicLabel,
      currentModule: currentModule ?? this.currentModule,
      currentIntentTypeName:
          currentIntentTypeName ?? this.currentIntentTypeName,
      currentEntityKind: currentEntityKind ?? this.currentEntityKind,
      currentEntityLabel: currentEntityLabel ?? this.currentEntityLabel,
      currentDateFrom: currentDateFrom ?? this.currentDateFrom,
      currentDateTo: currentDateTo ?? this.currentDateTo,
      currentDateLabel: currentDateLabel ?? this.currentDateLabel,
      pendingAuthorization: pendingAuthorization ?? this.pendingAuthorization,
      pendingActionLabel: pendingActionLabel ?? this.pendingActionLabel,
      pendingModule: pendingModule ?? this.pendingModule,
      pendingQuestion: pendingQuestion ?? this.pendingQuestion,
      pendingSourceText: pendingSourceText ?? this.pendingSourceText,
      pendingIntentTypeName:
          pendingIntentTypeName ?? this.pendingIntentTypeName,
      pendingSourceTurn: pendingSourceTurn ?? this.pendingSourceTurn,
      pendingDateFrom: pendingDateFrom ?? this.pendingDateFrom,
      pendingDateTo: pendingDateTo ?? this.pendingDateTo,
      pendingDateLabel: pendingDateLabel ?? this.pendingDateLabel,
      lastQueryText: lastQueryText ?? this.lastQueryText,
      lastQueryResultKind: lastQueryResultKind ?? this.lastQueryResultKind,
      lastAssistantTurn: lastAssistantTurn ?? this.lastAssistantTurn,
      lastUserTurn: lastUserTurn ?? this.lastUserTurn,
    );
  }

  /// Clears the outstanding pendency while keeping the current topic facts.
  OperationalConversationState withoutPending() => OperationalConversationState(
    currentTopic: currentTopic,
    currentTopicLabel: currentTopicLabel,
    currentModule: currentModule,
    currentIntentTypeName: currentIntentTypeName,
    currentEntityKind: currentEntityKind,
    currentEntityLabel: currentEntityLabel,
    currentDateFrom: currentDateFrom,
    currentDateTo: currentDateTo,
    currentDateLabel: currentDateLabel,
    lastQueryText: lastQueryText,
    lastQueryResultKind: lastQueryResultKind,
    lastAssistantTurn: lastAssistantTurn,
    lastUserTurn: lastUserTurn,
  );
  Map<String, Object?> toDeterministicMap() => {
    'currentTopic': currentTopic,
    'currentModule': currentModule?.name,
    'currentIntentTypeName': currentIntentTypeName,
    'currentEntityKind': currentEntityKind,
    'currentEntityLabel': currentEntityLabel,
    'currentDateFrom': currentDateFrom?.toIso8601String(),
    'currentDateTo': currentDateTo?.toIso8601String(),
    'currentDateLabel': currentDateLabel,
    'pendingAuthorization': pendingAuthorization,
    'pendingActionLabel': pendingActionLabel,
    'pendingModule': pendingModule?.name,
    'pendingQuestion': pendingQuestion,
    'pendingSourceText': pendingSourceText,
    'pendingIntentTypeName': pendingIntentTypeName,
    'pendingSourceTurn': pendingSourceTurn,
    'pendingDateFrom': pendingDateFrom?.toIso8601String(),
    'pendingDateTo': pendingDateTo?.toIso8601String(),
    'pendingDateLabel': pendingDateLabel,
    'lastQueryText': lastQueryText,
    'lastQueryResultKind': lastQueryResultKind,
    'lastAssistantTurn': lastAssistantTurn,
    'lastUserTurn': lastUserTurn,
    'persists': false,
    'altersErp': false,
    'executesActions': false,
  };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is OperationalConversationState &&
            other.currentTopic == currentTopic &&
            other.currentTopicLabel == currentTopicLabel &&
            other.currentModule == currentModule &&
            other.currentIntentTypeName == currentIntentTypeName &&
            other.currentEntityKind == currentEntityKind &&
            other.currentEntityLabel == currentEntityLabel &&
            other.currentDateFrom == currentDateFrom &&
            other.currentDateTo == currentDateTo &&
            other.currentDateLabel == currentDateLabel &&
            other.pendingAuthorization == pendingAuthorization &&
            other.pendingActionLabel == pendingActionLabel &&
            other.pendingModule == pendingModule &&
            other.pendingQuestion == pendingQuestion &&
            other.pendingSourceText == pendingSourceText &&
            other.pendingIntentTypeName == pendingIntentTypeName &&
            other.pendingSourceTurn == pendingSourceTurn &&
            other.pendingDateFrom == pendingDateFrom &&
            other.pendingDateTo == pendingDateTo &&
            other.pendingDateLabel == pendingDateLabel &&
            other.lastQueryText == lastQueryText &&
            other.lastQueryResultKind == lastQueryResultKind &&
            other.lastAssistantTurn == lastAssistantTurn &&
            other.lastUserTurn == lastUserTurn;
  }

  @override
  int get hashCode => Object.hashAll([
    currentTopic,
    currentTopicLabel,
    currentModule,
    currentIntentTypeName,
    currentEntityKind,
    currentEntityLabel,
    currentDateFrom,
    currentDateTo,
    currentDateLabel,
    pendingAuthorization,
    pendingActionLabel,
    pendingModule,
    pendingQuestion,
    pendingSourceText,
    pendingIntentTypeName,
    pendingSourceTurn,
    pendingDateFrom,
    pendingDateTo,
    pendingDateLabel,
    lastQueryText,
    lastQueryResultKind,
    lastAssistantTurn,
    lastUserTurn,
  ]);
}
