/// FASE 4A — the Agent Core's operational **mission** model.
///
/// A mission is what turns the DJ PRO AI from "a chatbot that calls functions"
/// into an operational brain: the user states an *objective*, and the brain
/// progressively discovers the event, its related records and its pending
/// items, deciding on its own which read tool advances the investigation.
///
/// This file holds **state only**. It queries nothing, decides nothing and
/// writes nothing — the planner (`AgentMissionPlanner`), the consolidator
/// (`MissionFactConsolidator`) and the conclusion builder
/// (`MissionConclusionBuilder`) own the behaviour, and the Agent Core engine
/// owns the lifecycle. That keeps the mission reusable by every surface
/// (PLAY today, WhatsApp later) without a surface-specific memory.
///
/// FASE 4A is deliberately **read-only**: a mission never mutates the ERP.
library;

/// Where the mission is in its lifecycle.
enum AgentMissionStatus {
  /// Collecting evidence (or planning the next read).
  investigating,

  /// Blocked on information only the user can give (e.g. which of two events).
  awaitingUser,

  /// The objective was answered with sufficient evidence.
  completed,

  /// The objective was answered, but coverage is incomplete (gaps found).
  partial,

  /// The objective could not be answered reliably (tool failures, no data).
  failed,
}

/// How much of the objective the mission could actually verify.
enum AgentMissionCoverage {
  /// All relevant checks ran and no coverage gap exists.
  full,

  /// Some related information could not be verified (missing record or tool).
  partial,

  /// Nothing could be verified.
  none,
}

/// The nature of a mission issue — so the answer never conflates a real
/// problem with an unverified absence.
enum AgentMissionIssueKind {
  /// A **concrete, evidenced problem** (e.g. equipment without available stock).
  problem,

  /// A related record was searched for and legitimately does not exist
  /// (e.g. no contract linked to the event) — that is evidence, not an error.
  missing,

  /// A check could not be performed at all (no tool / tool failure), so nothing
  /// can be asserted about it.
  unverified,
}

/// One structured fact the mission discovered.
///
/// Facts come from real tool results only. [key] deduplicates repeated reads of
/// the same record, and [verified] is `true` only when the value came from a
/// successful read (never from an assumption).
class AgentMissionFact {
  const AgentMissionFact({
    required this.type,
    required this.sourceTool,
    required this.key,
    this.verified = true,
    this.attributes = const {},
  });

  /// Semantic kind, aligned with the ERP modules the mission touched:
  /// `event`, `event_selected`, `client`, `quote`, `contract`,
  /// `contract_absence`, `equipment_demand`, `equipment_availability`,
  /// `event_lots`, `lot_absence`, `event_vehicles`, `vehicle_absence`.
  final String type;

  /// Wire name of the read tool that produced the fact.
  final String sourceTool;

  /// Stable identity of the fact (dedup across repeated reads).
  final String key;

  /// True when the fact came from a successful read of the real data.
  final bool verified;

  /// Allowlisted attributes. Never invents fields: keys mirror the tool payload.
  final Map<String, Object?> attributes;

  AgentMissionFact copyWith({
    String? type,
    String? sourceTool,
    bool? verified,
    Map<String, Object?>? attributes,
  }) => AgentMissionFact(
    type: type ?? this.type,
    sourceTool: sourceTool ?? this.sourceTool,
    key: key,
    verified: verified ?? this.verified,
    attributes: attributes ?? this.attributes,
  );

  Map<String, Object?> toDeterministicMap() {
    final keys = attributes.keys.toList()..sort();
    return {
      'type': type,
      'sourceTool': sourceTool,
      'verified': verified,
      'attributes': {for (final k in keys) k: attributes[k]},
    };
  }
}

/// A structured issue found (or a coverage gap) — the "pendências".
class AgentMissionIssue {
  const AgentMissionIssue({
    required this.kind,
    required this.message,
    this.sourceTool = '',
  });

  final AgentMissionIssueKind kind;
  final String message;
  final String sourceTool;

  Map<String, Object?> toDeterministicMap() => {
    'kind': kind.name,
    'message': message,
    'sourceTool': sourceTool,
  };
}

/// The structured conclusion the mission reaches **before** any wording.
///
/// The textual answer is derived from this; it is never the source of truth.
class AgentMissionResult {
  const AgentMissionResult({
    required this.status,
    required this.coverage,
    this.facts = const [],
    this.issues = const [],
    this.verifiedPoints = const [],
  });

  final AgentMissionStatus status;
  final AgentMissionCoverage coverage;

  /// The facts the conclusion is built from (verified reads only).
  final List<AgentMissionFact> facts;

  /// Problems, missing records and unverified checks.
  final List<AgentMissionIssue> issues;

  /// Human-readable sentences for the confirmed facts, in mission order.
  final List<String> verifiedPoints;

  bool get hasIssues => issues.isNotEmpty;

  List<AgentMissionIssue> issuesOf(AgentMissionIssueKind kind) => [
    for (final issue in issues)
      if (issue.kind == kind) issue,
  ];

  Map<String, Object?> toDeterministicMap() => {
    'status': status.name,
    'coverage': coverage.name,
    'verifiedPoints': verifiedPoints,
    'issues': [for (final issue in issues) issue.toDeterministicMap()],
    'facts': [for (final fact in facts) fact.toDeterministicMap()],
  };
}

/// The objective the user stated, in structural terms.
class AgentMissionGoal {
  const AgentMissionGoal({required this.text, this.reference, this.dayIso});

  /// The user's own words (kept verbatim for traceability).
  final String text;

  /// Entity reference the user mentioned (event noun, client name or both).
  final String? reference;

  /// Anchor day (`yyyy-MM-dd`) when the user named a date.
  final String? dayIso;

  AgentMissionGoal copyWith({String? reference, String? dayIso}) =>
      AgentMissionGoal(
        text: text,
        reference: reference ?? this.reference,
        dayIso: dayIso ?? this.dayIso,
      );

  Map<String, Object?> toDeterministicMap() => {
    'text': text,
    'reference': reference,
    'dayIso': dayIso,
  };
}

/// FASE 4A — conversation-scoped mission state.
///
/// Deliberately generic: it knows nothing about "casamento" or any particular
/// date. It tracks the goal, the facts discovered, the probes already run, the
/// pendências and the conclusion — the raw material the planner reasons over.
class AgentMission {
  AgentMission({
    required this.id,
    required this.goal,
    this.reference,
    this.dayIso,
    this.status = AgentMissionStatus.investigating,
  });

  /// Opens a mission from a structural goal.
  factory AgentMission.open(AgentMissionGoal goal, {required String id}) =>
      AgentMission(
        id: id,
        goal: goal.text,
        reference: goal.reference,
        dayIso: goal.dayIso,
      );

  final String id;

  /// The objective, verbatim.
  final String goal;

  /// Known context: the entity the user referred to.
  String? reference;

  /// Known context: the anchor day (`yyyy-MM-dd`), when named.
  String? dayIso;

  AgentMissionStatus status;

  /// Question asked when the mission needs the user (status `awaitingUser`).
  String? question;

  /// Read probes already executed (`agenda:day`, `quote:event`, …), so the
  /// planner never repeats a scan that returned nothing.
  final Set<String> probes = {};

  /// Wire names of the tools used, in order.
  final List<String> toolsUsed = [];

  /// Facts discovered from real reads.
  final List<AgentMissionFact> facts = [];

  /// Pendências that are legitimately "not found" (evidence, not error).
  final List<String> unresolvedItems = [];

  /// Tool failures (cannot be asserted about).
  final List<String> errors = [];

  /// Number of reasoning steps spent.
  int steps = 0;

  /// The structured conclusion, once reached.
  AgentMissionResult? conclusion;

  bool get isOpen =>
      status == AgentMissionStatus.investigating ||
      status == AgentMissionStatus.awaitingUser;

  bool get hasConclusion => conclusion != null;

  /// Adds or replaces a fact by (type, key), so re-reading a record updates it
  /// instead of duplicating it.
  void addFact(AgentMissionFact fact) {
    final index = facts.indexWhere(
      (existing) => existing.type == fact.type && existing.key == fact.key,
    );
    if (index >= 0) {
      facts[index] = fact;
    } else {
      facts.add(fact);
    }
  }

  List<AgentMissionFact> factsOf(String type) => [
    for (final fact in facts)
      if (fact.type == type) fact,
  ];

  AgentMissionFact? factOf(String type) {
    for (final fact in facts) {
      if (fact.type == type) return fact;
    }
    return null;
  }

  bool hasFact(String type) => facts.any((f) => f.type == type);

  void noteTool(String name) {
    if (!toolsUsed.contains(name)) toolsUsed.add(name);
  }

  void addUnresolved(String message) {
    if (!unresolvedItems.contains(message)) unresolvedItems.add(message);
  }

  void addError(String message) {
    if (!errors.contains(message)) errors.add(message);
  }

  Map<String, Object?> toSnapshot() => {
    'id': id,
    'goal': goal,
    'reference': reference,
    'dayIso': dayIso,
    'status': status.name,
    'question': question,
    'probes': probes.toList()..sort(),
    'toolsUsed': toolsUsed,
    'facts': [for (final fact in facts) fact.toDeterministicMap()],
    'unresolvedItems': unresolvedItems,
    'errors': errors,
    'steps': steps,
    if (conclusion != null) 'conclusion': conclusion!.toDeterministicMap(),
  };
}
