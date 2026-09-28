import '../../models/assistant_read_filter.dart';
import '../../models/assistant_read_pagination.dart';
import '../../models/assistant_read_projection.dart';
import '../../models/assistant_read_sort.dart';
import '../play_agenda_tools/play_agenda_tools.dart';
import 'play_module.dart';

/// High-level structured read request for the PLAY query port.
///
/// Module-agnostic: adapters decide how filters/window map to each ERP module.
/// [windowFrom]/[windowTo] become generic `from`/`to` (gte/lte) filters, and
/// each adapter interprets them with its own domain semantics (e.g. quote →
/// event date window, agenda → occupancy overlap).
class PlayModuleQueryRequest {
  const PlayModuleQueryRequest({
    required this.module,
    this.filters = const [],
    this.windowFrom,
    this.windowTo,
    this.periodStart,
    this.periodEnd,
    this.agendaTool,
    this.projection = const AssistantReadProjection(),
    this.sorting = const [],
    this.pagination = const AssistantReadPagination(),
  });

  final PlayModule module;
  final List<AssistantReadFilter> filters;
  final DateTime? windowFrom;
  final DateTime? windowTo;

  /// FEATURE-025 — optional time-of-day window inside [windowFrom]
  /// (e.g. "depois das 20h"). Agenda-only: other modules ignore it.
  final DateTime? periodStart;
  final DateTime? periodEnd;

  /// FEATURE-025 — concrete agenda tool requested by the planner. Null keeps
  /// the generic module read.
  final PlayAgendaToolId? agendaTool;
  final AssistantReadProjection projection;
  final List<AssistantReadSort> sorting;
  final AssistantReadPagination pagination;

  Map<String, Object?> toDeterministicMap() {
    final sortedFilters = [...filters]
      ..sort((a, b) {
        final byField = a.field.compareTo(b.field);
        if (byField != 0) return byField;
        return a.value.compareTo(b.value);
      });
    return {
      'module': module.name,
      'windowFrom': windowFrom?.toIso8601String(),
      'windowTo': windowTo?.toIso8601String(),
      if (periodStart != null)
        'periodStart': periodStart!.toIso8601String(),
      if (periodEnd != null) 'periodEnd': periodEnd!.toIso8601String(),
      if (agendaTool != null) 'agendaTool': agendaTool!.wireName,
      'filters': sortedFilters.map((f) => f.toDeterministicMap()).toList(),
      'projection': projection.toDeterministicMap(),
      'sorting': sorting.map((s) => s.toDeterministicMap()).toList(),
      'pagination': pagination.toDeterministicMap(),
    };
  }
}
