import '../../models/assistant_read_filter.dart';
import '../../models/assistant_read_pagination.dart';
import '../../models/assistant_read_projection.dart';
import '../../models/assistant_read_sort.dart';
import '../play_agenda_tools/play_agenda_tools.dart';
import '../play_module_query/play_module.dart';

/// One module query inside a [PlayQueryPlan].
///
/// Pure value — describes *what* should be read, never mutates the ERP.
/// [windowFrom]/[windowTo] map to the C2 port window; [filters] are generic
/// allowlisted filters interpreted by each module adapter.
class PlayQueryPlanStep {
  const PlayQueryPlanStep({
    required this.module,
    required this.priority,
    required this.reason,
    this.filters = const [],
    this.windowFrom,
    this.windowTo,
    this.periodStart,
    this.periodEnd,
    this.agendaTool,
    this.projection = const AssistantReadProjection(),
    this.sorting = const [],
    this.pagination = const AssistantReadPagination(),
    this.dependsOn = const [],
  });

  final PlayModule module;

  /// Generic filters (field/operator/value) — never concrete ERP DTOs.
  final List<AssistantReadFilter> filters;

  final DateTime? windowFrom;
  final DateTime? windowTo;

  /// FEATURE-025 — optional time-of-day window inside [windowFrom]. Lets the
  /// planner express "depois das 20h" without weakening the day-based window.
  final DateTime? periodStart;
  final DateTime? periodEnd;

  /// FEATURE-025 — the concrete agenda tool this step asks for. Null keeps the
  /// generic module read (a plain listing for the window).
  final PlayAgendaToolId? agendaTool;
  final AssistantReadProjection projection;
  final List<AssistantReadSort> sorting;
  final AssistantReadPagination pagination;

  /// Execution priority — lower values run first (deterministic order).
  final int priority;

  /// Modules whose result this step logically depends on (ordering hint).
  final List<PlayModule> dependsOn;

  /// Deterministic human-readable justification of this step.
  final String reason;

  Map<String, Object?> toDeterministicMap() {
    final sortedFilters = [...filters]
      ..sort((a, b) {
        final byField = a.field.compareTo(b.field);
        if (byField != 0) return byField;
        final byOp = a.operator.compareTo(b.operator);
        if (byOp != 0) return byOp;
        return a.value.compareTo(b.value);
      });
    return {
      'module': module.name,
      'filters': sortedFilters.map((f) => f.toDeterministicMap()).toList(),
      'windowFrom': windowFrom?.toIso8601String(),
      'windowTo': windowTo?.toIso8601String(),
      if (periodStart != null)
        'periodStart': periodStart!.toIso8601String(),
      if (periodEnd != null) 'periodEnd': periodEnd!.toIso8601String(),
      if (agendaTool != null) 'agendaTool': agendaTool!.wireName,
      'projection': projection.toDeterministicMap(),
      'sorting': sorting.map((s) => s.toDeterministicMap()).toList(),
      'pagination': pagination.toDeterministicMap(),
      'priority': priority,
      'dependsOn': dependsOn.map((m) => m.name).toList(),
      'reason': reason,
    };
  }
}
