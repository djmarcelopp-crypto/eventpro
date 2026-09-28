import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/agenda_occupancy.dart';
import '../utils/agenda_query_service.dart';

/// ERP agenda read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the agenda module; depends on assistant contracts only. Window
/// filters `from`/`to` (gte/lte ISO dates) select occupancies overlapping the
/// requested period.
class AgendaAssistantReadAdapter implements AssistantReadAdapter {
  AgendaAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final AgendaQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  @override
  String get name => 'AgendaAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.agenda;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.agenda;
  }

  @override
  Future<AssistantReadResult> execute(AssistantReadQuery query) async {
    final started = _clock();
    final pagination = query.pagination.clampToMax();
    final warnings = <String>[];

    final fromIso = _filterValue(
      query.filters,
      'from',
      operators: const {'gte'},
    );
    final toIso = _filterValue(query.filters, 'to', operators: const {'lte'});
    final from = _tryParseDay(fromIso);
    final to = _tryParseDay(toIso);

    final page = await _service.queryWindow(
      from: from,
      to: to,
      offset: pagination.offset,
      limit: pagination.limit,
    );

    if (page.scanCapped) {
      warnings.add(
        'Varredura limitada a ${page.scannedCount} registros (listAll)',
      );
    }

    final records = page.items.map(_toRecord).toList(growable: false);
    final finished = _clock();

    return AssistantReadResult(
      queryId: query.id,
      module: module,
      records: records,
      metadata: AssistantReadMetadata(
        timestamp: finished.toUtc(),
        source: dataSource,
        appliedFilters: query.filters.where((f) => f.isValid).toList(),
        pagination: pagination,
        executionTimeMs: _elapsed(started, finished),
        totalMatched: page.totalMatched,
        warnings: warnings,
      ),
    );
  }

  /// Allowlisted attributes only. Never exposes source ids.
  static AssistantReadRecord _toRecord(AgendaOccupancy occupancy) {
    return AssistantReadRecord(
      id: occupancy.id,
      displayName: occupancy.title,
      attributes: {
        'title': occupancy.title,
        'kind': occupancy.kind.name,
        // FEATURE-025 — full ISO datetimes. A date-only value silently dropped
        // the time and left the assistant unable to answer "que horas começa /
        // termina", even though every consumer already parses ISO datetimes.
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

  static String? _filterValue(
    List<AssistantReadFilter> filters,
    String field, {
    required Set<String> operators,
  }) {
    for (final filter in filters) {
      if (filter.field.trim().toLowerCase() != field) continue;
      if (!operators.contains(filter.operator.trim().toLowerCase())) continue;
      final value = filter.value.trim();
      if (value.isEmpty) return null;
      return value;
    }
    return null;
  }

  static DateTime? _tryParseDay(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(iso.trim());
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// FEATURE-025 — full ISO datetime (wall clock, no timezone conversion).
  static String _isoDateTime(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final mo = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    final h = value.hour.toString().padLeft(2, '0');
    final mi = value.minute.toString().padLeft(2, '0');
    return '$y-$mo-${d}T$h:$mi:00';
  }

  static int _elapsed(DateTime start, DateTime end) {
    final ms = end.difference(start).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }
}
