import 'play_query_plan_step.dart';
import 'play_query_planner_kind.dart';

/// Deterministic read plan produced by the C3 query planner.
///
/// Represents the identified intent, the required modules, filters, date
/// window, projection, ordering, pagination, priorities, dependencies and the
/// deterministic justification. Always read-only — never plans ERP writes.
class PlayQueryPlan {
  const PlayQueryPlan({
    required this.id,
    required this.kind,
    required this.intentTypeName,
    this.steps = const [],
    this.candidateModules = const [],
    this.disabledCapabilities = const [],
    this.dateFrom,
    this.dateTo,
    this.dateLabel,
    this.clarificationReason,
    this.reason = '',
  });

  /// Deterministic id derived from the plan content (never a timestamp).
  final String id;
  final PlayQueryPlannerKind kind;
  final String intentTypeName;

  /// Concrete module reads to execute (already capability-filtered).
  final List<PlayQueryPlanStep> steps;

  /// All modules considered as candidates for this input.
  final List<String> candidateModules;

  /// Capability names the input would require but that are not enabled.
  /// Those modules are never queried and no invented fallback is produced.
  final List<String> disabledCapabilities;

  final DateTime? dateFrom;
  final DateTime? dateTo;
  final String? dateLabel;
  final String? clarificationReason;
  final String reason;

  /// C3 is exclusively read-only.
  bool get isReadOnly => true;

  bool get needsClarification =>
      kind == PlayQueryPlannerKind.needsClarification;

  bool get isQuery => kind == PlayQueryPlannerKind.query;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'intentTypeName': intentTypeName,
    'dateFrom': dateFrom?.toIso8601String(),
    'dateTo': dateTo?.toIso8601String(),
    'dateLabel': dateLabel,
    'steps': steps.map((s) => s.toDeterministicMap()).toList(),
    'candidateModules': List<String>.from(candidateModules),
    'disabledCapabilities': List<String>.from(disabledCapabilities),
    'clarificationReason': clarificationReason,
    'reason': reason,
    'isReadOnly': isReadOnly,
    'altersErp': false,
    'executesActions': false,
  };
}
