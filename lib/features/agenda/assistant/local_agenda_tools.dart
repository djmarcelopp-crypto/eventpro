import '../../assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import '../models/agenda_availability_result.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_availability_analyzer.dart';
import '../utils/agenda_query_service.dart';

/// Real implementation of the PLAY Agenda tool port.
///
/// Lives in the agenda module and depends on the assistant contracts only. It
/// reads through [AgendaQueryService] — the very same service the Agenda UI
/// uses — and analyzes through the pure [AgendaAvailabilityAnalyzer]. No tool
/// invents data: every record and every free window comes from a real query.
/// Read-only: this class never persists.
class LocalAgendaTools implements PlayAgendaToolPort {
  LocalAgendaTools(
    this._service, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AgendaQueryService _service;
  final DateTime Function() _clock;

  static const List<PlayAgendaToolId> _declared = PlayAgendaToolId.values;

  @override
  List<PlayAgendaToolId> toolIds() => List.unmodifiable(_declared);

  @override
  bool supports(PlayAgendaToolId toolId) => true;

  @override
  Future<PlayAgendaToolResult> execute({
    required PlayAgendaToolRequest request,
    required bool enabled,
  }) async {
    if (!enabled) {
      return PlayAgendaToolResult.failed(
        request.toolId,
        message: 'Consulta de agenda desabilitada nesta configuração.',
      );
    }
    try {
      // Awaited inside the guard: an un-awaited future would let a repository
      // failure escape and surface as an unhandled error instead of a failed
      // tool result.
      final result = await switch (request.toolId) {
        PlayAgendaToolId.getEventsByDate => _getEventsByDate(request),
        PlayAgendaToolId.getEventsByDateRange => _getEventsByDateRange(request),
        PlayAgendaToolId.findEvent => _findEvent(request),
        PlayAgendaToolId.getEventDetails => _getEventDetails(request),
        PlayAgendaToolId.checkAvailability => _checkAvailability(request),
        PlayAgendaToolId.checkConflicts => _checkConflicts(request),
      };
      return result;
    } catch (_) {
      // Never surface an internal failure as an empty (and therefore
      // reassuring) agenda.
      return PlayAgendaToolResult.failed(
        request.toolId,
        message: 'Não consegui consultar a agenda agora.',
      );
    }
  }

  // ------------------------------------------------------------- listings

  Future<PlayAgendaToolResult> _getEventsByDate(
    PlayAgendaToolRequest request,
  ) async {
    final day = request.date ?? request.windowFrom;
    if (day == null) {
      return PlayAgendaToolResult.needsClarification(
        request.toolId,
        failureMessage: 'Informe a data que devo consultar.',
      );
    }
    final page = await _service.queryWindow(
      from: day,
      to: day,
      offset: 0,
      limit: request.limit,
    );
    return _listResult(request.toolId, page, day: day);
  }

  Future<PlayAgendaToolResult> _getEventsByDateRange(
    PlayAgendaToolRequest request,
  ) async {
    final from = request.windowFrom ?? request.date;
    if (from == null) {
      return PlayAgendaToolResult.needsClarification(
        request.toolId,
        failureMessage: 'Informe o período que devo consultar.',
      );
    }
    final page = await _service.queryWindow(
      from: from,
      to: request.windowTo ?? request.date ?? from,
      offset: 0,
      limit: request.limit,
    );
    return _listResult(request.toolId, page, day: from);
  }

  PlayAgendaToolResult _listResult(
    PlayAgendaToolId toolId,
    AgendaQueryPage page, {
    required DateTime day,
  }) {
    final warnings = <String>[
      if (page.scanCapped)
        'Varredura limitada a ${page.scannedCount} registros.',
    ];
    if (page.items.isEmpty) {
      return PlayAgendaToolResult(
        toolId: toolId,
        status: PlayAgendaToolStatus.empty,
        totalMatched: page.totalMatched,
        warnings: warnings,
      );
    }
    return PlayAgendaToolResult(
      toolId: toolId,
      status: PlayAgendaToolStatus.found,
      records: page.items.map(_toRecord).toList(growable: false),
      totalMatched: page.totalMatched,
      warnings: warnings,
    );
  }

  // ---------------------------------------------------------- locate one

  Future<PlayAgendaToolResult> _findEvent(PlayAgendaToolRequest request) async {
    final term = request.term?.trim();
    final anchor = request.windowFrom ?? request.date;
    final now = request.now ?? _clock();
    // "próximo evento" is anchored on now; a named search is anchored on the
    // provided window so an explicit date is never overridden by the clock.
    final from = term == null || term.isEmpty
        ? _dayOf(anchor ?? now)
        : (anchor == null ? null : _dayOf(anchor));
    if (from == null) {
      return PlayAgendaToolResult.needsClarification(
        request.toolId,
        failureMessage: 'Informe o período em que devo procurar o evento.',
      );
    }

    final page = await _service.queryWindow(
      from: from,
      to: request.windowTo,
      offset: 0,
      limit: AgendaQueryService.defaultMaxScan,
    );
    var candidates = page.items.toList(growable: false);
    if (term != null && term.isNotEmpty) {
      candidates = _matchByTerm(candidates, term);
    }
    if (term == null || term.isEmpty) {
      // "Próximo evento" never returns something already in the past.
      candidates = candidates
          .where((o) => !o.start.isBefore(_minuteOf(now)))
          .toList(growable: false);
    }
    if (candidates.isEmpty) {
      return PlayAgendaToolResult(
        toolId: request.toolId,
        status: PlayAgendaToolStatus.empty,
      );
    }
    final sorted = candidates.toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return PlayAgendaToolResult(
      toolId: request.toolId,
      status: PlayAgendaToolStatus.found,
      records: [ _toRecord(sorted.first) ],
      totalMatched: sorted.length,
    );
  }

  Future<PlayAgendaToolResult> _getEventDetails(
    PlayAgendaToolRequest request,
  ) async {
    final term = request.term?.trim();
    if (term == null || term.isEmpty) {
      return PlayAgendaToolResult.needsClarification(
        request.toolId,
        failureMessage: 'Qual evento devo detalhar?',
      );
    }
    final result = await _findEvent(request);
    return PlayAgendaToolResult(
      toolId: request.toolId,
      status: result.status,
      records: result.records,
      totalMatched: result.totalMatched,
      warnings: result.warnings,
      failureMessage: result.failureMessage,
    );
  }

  // ------------------------------------------------------------ analysis

  Future<PlayAgendaToolResult> _checkAvailability(
    PlayAgendaToolRequest request,
  ) async {
    final analysis = await _analyze(request);
    if (analysis == null) {
      return PlayAgendaToolResult.needsClarification(
        request.toolId,
        failureMessage: 'Informe o dia ou o período que devo verificar.',
      );
    }
    final result = analysis.result;
    return PlayAgendaToolResult(
      toolId: request.toolId,
      // A free day is a real, positive answer — not an empty read.
      status: PlayAgendaToolStatus.found,
      records: result.occupancies.map(_toRecord).toList(growable: false),
      availability: PlayAgendaAvailabilityFacts(
        status: switch (result.status) {
          AgendaAvailabilityStatus.free => 'free',
          AgendaAvailabilityStatus.partial => 'partial',
          AgendaAvailabilityStatus.busy => 'busy',
        },
        freeIntervals: [
          for (final free in result.freeIntervals)
            PlayAgendaFreeWindow(start: free.start, end: free.end),
        ],
        occupancyCount: result.occupancies.length,
      ),
      totalMatched: result.occupancies.length,
    );
  }

  Future<PlayAgendaToolResult> _checkConflicts(
    PlayAgendaToolRequest request,
  ) async {
    final analysis = await _analyze(request);
    if (analysis == null) {
      return PlayAgendaToolResult.needsClarification(
        request.toolId,
        failureMessage: 'Informe o dia ou o período que devo verificar.',
      );
    }
    final result = analysis.result;
    final conflicts = [
      for (final conflict in result.conflicts)
        PlayAgendaConflictFact(
          firstTitle: conflict.first.title,
          secondTitle: conflict.second.title,
          overlapStart: conflict.first.start.isAfter(conflict.second.start)
              ? conflict.first.start
              : conflict.second.start,
        ),
    ];
    return PlayAgendaToolResult(
      toolId: request.toolId,
      status: conflicts.isEmpty
          ? PlayAgendaToolStatus.empty
          : PlayAgendaToolStatus.found,
      records: result.occupancies.map(_toRecord).toList(growable: false),
      conflicts: conflicts,
      totalMatched: conflicts.length,
    );
  }

  Future<({AgendaAvailabilityResult result, DateTime day})?> _analyze(
    PlayAgendaToolRequest request,
  ) async {
    final interval = request.resolveInterval();
    if (interval == null) return null;
    if (!interval.end.isAfter(interval.start)) return null;
    final day = DateTime(
      interval.start.year,
      interval.start.month,
      interval.start.day,
    );
    // Fetch every occupancy overlapping ANY civil day the interval touches —
    // not just the first one. `AgendaAvailabilityAnalyzer` then clips precisely
    // to [interval.start, interval.end]. Querying only `day..day` silently
    // dropped every other day of a week/month range.
    final lastDay = DateTime(
      interval.end.year,
      interval.end.month,
      interval.end.day,
    );
    final page = await _service.queryWindow(
      from: day,
      to: lastDay,
      offset: 0,
      limit: AgendaQueryService.defaultMaxScan,
    );
    return (
      result: AgendaAvailabilityAnalyzer.analyze(
        date: day,
        occupancies: page.items,
        periodStart: interval.start,
        periodEnd: interval.end,
      ),
      day: day,
    );
  }

  // ------------------------------------------------------------- helpers

  static List<AgendaOccupancy> _matchByTerm(
    List<AgendaOccupancy> occupancies,
    String term,
  ) {
    final folded = _fold(term);
    return occupancies
        .where((o) => _fold(o.title).contains(folded))
        .toList(growable: false);
  }

  static String _fold(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[áàâãä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[íìîï]'), 'i')
      .replaceAll(RegExp('[óòôõö]'), 'o')
      .replaceAll(RegExp('[úùûü]'), 'u')
      .replaceAll('ç', 'c')
      .trim();

  static DateTime _dayOf(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _minuteOf(DateTime value) => DateTime(
    value.year,
    value.month,
    value.day,
    value.hour,
    value.minute,
  );

  /// Allowlisted attributes only — same keys as the C2 agenda adapter.
  /// Times are full ISO datetimes: "que horas começa/termina" depends on them.
  static PlayAgendaToolRecord _toRecord(AgendaOccupancy occupancy) {
    return PlayAgendaToolRecord(
      displayName: occupancy.title,
      attributes: {
        'title': occupancy.title,
        'kind': occupancy.kind.name,
        'startIso': _isoDateTime(occupancy.start),
        'endIso': _isoDateTime(occupancy.end),
        'scope': occupancy.scope.name,
        if (occupancy.venue != null && occupancy.venue!.trim().isNotEmpty)
          'venue': occupancy.venue!,
        if (occupancy.localAddress != null &&
            occupancy.localAddress!.trim().isNotEmpty)
          'localAddress': occupancy.localAddress!,
        if (occupancy.notes != null && occupancy.notes!.trim().isNotEmpty)
          'notes': occupancy.notes!,
      },
    );
  }

  static String _isoDateTime(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final mo = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    final h = value.hour.toString().padLeft(2, '0');
    final mi = value.minute.toString().padLeft(2, '0');
    return '$y-$mo-${d}T$h:$mi:00';
  }
}
