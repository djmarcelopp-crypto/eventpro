import '../play_module_query/play_module_query.dart';
import 'play_query_plan.dart';

/// Structured outcome of executing a [PlayQueryPlan] through the C2
/// [PlayModuleQueryPort] — the deterministic results forwarded to the next
/// checkpoint (C4 synthesis). Always read-only.
class PlayQueryPlannerExecutionResult {
  const PlayQueryPlannerExecutionResult({
    required this.plan,
    this.results = const {},
    this.executed = false,
    this.sequence = const [],
  });

  final PlayQueryPlan plan;

  /// Module-name → port result (only when the plan was executed).
  final Map<String, PlayModuleQueryResult> results;

  /// Whether the plan reached the execution stage (false for
  /// `needsClarification` / `unsupported`).
  final bool executed;

  /// Module names in deterministic execution order.
  final List<String> sequence;

  int get totalFoundRecords => results.values.fold<int>(
    0,
    (sum, r) =>
        sum +
        (r.kind == PlayModuleQueryResultKind.found ? r.records.length : 0),
  );

  Map<String, Object?> toDeterministicMap() {
    final keys = results.keys.toList()..sort();
    return {
      'plan': plan.toDeterministicMap(),
      'executed': executed,
      'sequence': List<String>.from(sequence),
      'totalFoundRecords': totalFoundRecords,
      'results': {for (final k in keys) k: results[k]!.toDeterministicMap()},
    };
  }
}
