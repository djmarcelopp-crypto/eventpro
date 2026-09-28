import '../domain/play_agenda_tools/play_agenda_tools.dart';
import '../domain/play_module_query/play_module_query.dart';
import 'assistant_capabilities.dart';

/// FEATURE-025 — routes Agenda reads through the DJ PRO AI tools.
///
/// A thin decorator over the existing [PlayModuleQueryPort]: every other module
/// keeps its current adapter path, and the Agenda is served by the named,
/// isolated tools (`getEventsByDate`, `checkAvailability`, `checkConflicts`…)
/// that read the same real services the Agenda UI uses.
///
/// This is what makes the single-brain rule concrete: the DJ does not get a
/// second Agenda implementation, it gets a tool surface over the one that
/// already exists.
class AgendaToolsQueryPort implements PlayModuleQueryPort {
  AgendaToolsQueryPort(this._delegate, {PlayAgendaToolPort? agendaTools})
    : _agendaTools = agendaTools;

  final PlayModuleQueryPort _delegate;
  final PlayAgendaToolPort? _agendaTools;

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    final tools = _agendaTools;
    if (request.module != PlayModule.agenda || tools == null) {
      return _delegate.query(request: request, capabilities: capabilities);
    }

    final toolId = _resolveTool(request);
    final result = await tools.execute(
      request: PlayAgendaToolRequest(
        toolId: toolId,
        date: request.windowFrom,
        windowFrom: request.windowFrom,
        windowTo: request.windowTo,
        periodStart: request.periodStart,
        periodEnd: request.periodEnd,
        term: _termOf(request),
        limit: request.pagination.limit,
      ),
      enabled: capabilities.canExecuteStructuredAgendaRead,
    );

    return _toModuleResult(request, result, toolId);
  }

  /// The planner already chose the tool. When it did not (a plain listing), the
  /// window decides: one day is a day query, anything wider is a range query.
  static PlayAgendaToolId _resolveTool(PlayModuleQueryRequest request) {
    final hinted = request.agendaTool;
    if (hinted != null) return hinted;
    final from = request.windowFrom;
    final to = request.windowTo;
    final singleDay =
        from != null &&
        (to == null ||
            (to.year == from.year && to.month == from.month && to.day == from.day));
    return singleDay
        ? PlayAgendaToolId.getEventsByDate
        : PlayAgendaToolId.getEventsByDateRange;
  }

  static String? _termOf(PlayModuleQueryRequest request) {
    for (final filter in request.filters) {
      final field = filter.field.trim().toLowerCase();
      if (field != 'name' && field != 'title' && field != 'event') continue;
      final value = filter.value.trim();
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  static PlayModuleQueryResult _toModuleResult(
    PlayModuleQueryRequest request,
    PlayAgendaToolResult result,
    PlayAgendaToolId toolId,
  ) {
    final records = [
      for (final record in result.records)
        PlayModuleQueryRecord(
          displayName: record.displayName,
          attributes: record.attributes,
        ),
    ];
    final analysis = _analysisOf(result, toolId);
    return PlayModuleQueryResult(
      module: PlayModule.agenda,
      kind: switch (result.status) {
        PlayAgendaToolStatus.found => PlayModuleQueryResultKind.found,
        PlayAgendaToolStatus.empty => PlayModuleQueryResultKind.notFound,
        PlayAgendaToolStatus.needsClarification =>
          PlayModuleQueryResultKind.invalidRequest,
        PlayAgendaToolStatus.failed => PlayModuleQueryResultKind.internalFallback,
      },
      records: records,
      totalMatched: result.totalMatched,
      scanCapped: result.warnings.isNotEmpty,
      warnings: result.warnings,
      failureMessage: result.failureMessage,
      analysis: analysis,
    );
  }

  static PlayModuleQueryAnalysis? _analysisOf(
    PlayAgendaToolResult result,
    PlayAgendaToolId toolId,
  ) {
    if (toolId == PlayAgendaToolId.checkConflicts) {
      return PlayModuleQueryAnalysis(
        status: result.conflicts.isEmpty ? 'clear' : 'conflicts',
        conflictPairs: [
          for (final conflict in result.conflicts)
            '${conflict.firstTitle}|${conflict.secondTitle}',
        ],
        occupancyCount: result.records.length,
      );
    }
    final availability = result.availability;
    if (availability == null) return null;
    return PlayModuleQueryAnalysis(
      status: availability.status,
      freeIntervals: [
        for (final free in availability.freeIntervals)
          PlayModuleQueryInterval(start: free.start, end: free.end),
      ],
      occupancyCount: availability.occupancyCount,
    );
  }
}
