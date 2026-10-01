import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/operational_lot_status.dart';
import '../utils/operational_lot_query_service.dart';

/// ERP operations read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the operations module; depends on assistant contracts only.
/// Filters:
/// - `status` with `eq` or `in` (status names: planned, preparing, ready,
///   inOperation, returning, review, finalized, cancelled);
/// - `number` with `eq` or `contains` (the `LOT-YYYY-NNNN` public number);
/// - `quoteId` with `eq` (originating quote — used internally only, never
///   echoed back in a record).
///
/// Date windows derived from "event + window" are not applicable to a lot
/// listing: the adapter warns and never fabricates a time-based result.
///
/// CP-5 is read-only. There is no lot write adapter, by design: the assistant
/// never creates a lot, advances its operational status, registers a movement
/// nor closes a checklist from the conversation.
class OperationalLotAssistantReadAdapter implements AssistantReadAdapter {
  OperationalLotAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final OperationalLotQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  @override
  String get name => 'OperationalLotAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.operationalLot;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.operationalLot;
  }

  @override
  Future<AssistantReadResult> execute(AssistantReadQuery query) async {
    final started = _clock();
    final pagination = query.pagination.clampToMax();
    final warnings = <String>[];

    final statusEq = _filterValue(
      query.filters,
      'status',
      operators: const {'eq'},
    );
    final statusIn = _filterValue(
      query.filters,
      'status',
      operators: const {'in'},
    );
    // Mirrors `QuoteAssistantReadAdapter`: an unrecognized status is reported as
    // a warning instead of silently widening the search.
    final statuses = <OperationalLotStatus>{};
    if (statusEq != null) {
      final parsed = _parseStatus(statusEq);
      if (parsed == null) {
        warnings.add('status desconhecido ignorado: $statusEq');
      } else {
        statuses.add(parsed);
      }
    }
    if (statusIn != null) {
      for (final part in statusIn.split(',')) {
        final parsed = _parseStatus(part.trim());
        if (parsed == null) {
          warnings.add('status desconhecido ignorado: ${part.trim()}');
        } else {
          statuses.add(parsed);
        }
      }
    }
    final exactNumber = _filterValue(
      query.filters,
      'number',
      operators: const {'eq'},
    );
    final numberContains = _filterValue(
      query.filters,
      'number',
      operators: const {'contains'},
    );
    final quoteId = _filterValue(
      query.filters,
      'quoteId',
      operators: const {'eq'},
    );

    if (_hasWindowFilters(query.filters)) {
      warnings.add('Janela de datas ignorada para o módulo Operações');
    }

    final page = await _service.query(
      number: exactNumber ?? numberContains,
      numberContains: exactNumber == null && numberContains != null,
      statuses: statuses.isEmpty ? null : statuses,
      quoteId: quoteId,
      offset: pagination.offset,
      limit: pagination.limit,
    );

    if (page.scanCapped) {
      warnings.add(
        'Varredura limitada a ${page.scannedCount} registros (listAll)',
      );
    }

    final records = page.items
        .map((item) => _toRecord(item, query.projection.fields))
        .toList(growable: false);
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

  /// Allowlisted attributes only. Never exposes the originating `quoteId`, the
  /// responsible team-member id or the internal notes.
  static AssistantReadRecord _toRecord(
    OperationalLotQueryItem item,
    List<String> projection,
  ) {
    final lot = item.lot;
    final all = <String, String>{
      'number': lot.number,
      'status': lot.status.name,
      'statusLabel': lot.status.label,
      if (_clean(lot.eventName) != null) 'eventName': _clean(lot.eventName)!,
      if (_clean(lot.clientName) != null) 'clientName': _clean(lot.clientName)!,
      if (lot.eventDate != null) 'eventDate': _dateOnly(lot.eventDate!),
      if (lot.eventEndDate != null) 'eventEndDate': _dateOnly(lot.eventEndDate!),
      if (_clean(lot.venueName) != null) 'venueName': _clean(lot.venueName)!,
    };
    final fields = projection
        .map((f) => f.trim())
        .where((f) => f.isNotEmpty)
        .toList(growable: false);
    final attributes = fields.isEmpty
        ? all
        : {
            for (final field in fields)
              if (all.containsKey(field)) field: all[field]!,
          };
    return AssistantReadRecord(
      id: lot.id,
      displayName: lot.number,
      attributes: attributes,
    );
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static String _dateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static OperationalLotStatus? _parseStatus(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final normalized = value.trim().toLowerCase();
    for (final status in OperationalLotStatus.values) {
      if (status.name.toLowerCase() == normalized) return status;
    }
    return null;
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

  static bool _hasWindowFilters(List<AssistantReadFilter> filters) {
    for (final filter in filters) {
      final field = filter.field.trim().toLowerCase();
      if (field == 'from' || field == 'to') return true;
    }
    return false;
  }

  static int _elapsed(DateTime start, DateTime end) {
    final ms = end.difference(start).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }
}
