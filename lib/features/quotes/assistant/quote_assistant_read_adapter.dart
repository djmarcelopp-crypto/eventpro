import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/quote.dart';
import '../models/quote_status.dart';
import '../utils/quote_money_display.dart';
import '../utils/quote_query_service.dart';

/// ERP quote read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the quotes module; depends on assistant contracts only.
class QuoteAssistantReadAdapter implements AssistantReadAdapter {
  QuoteAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final QuoteQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  @override
  String get name => 'QuoteAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.quote;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.quote;
  }

  @override
  Future<AssistantReadResult> execute(AssistantReadQuery query) async {
    final started = _clock();
    final pagination = query.pagination.clampToMax();
    final warnings = <String>[];

    final id = _filterValue(query.filters, 'id', operators: const {'eq'});
    final numberEq = _filterValue(
      query.filters,
      'number',
      operators: const {'eq'},
    );
    final numberContains = _filterValue(
      query.filters,
      'number',
      operators: const {'contains'},
    );
    final number = numberEq ?? numberContains;
    final numberIsContains = numberEq == null && numberContains != null;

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
    final statuses = <QuoteStatus>{};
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

    final clientName = _filterValue(
      query.filters,
      'clientdisplayname',
      operators: const {'eq', 'contains'},
    );

    final fromIso = _filterValue(
      query.filters,
      'from',
      operators: const {'gte'},
    );
    final toIso = _filterValue(query.filters, 'to', operators: const {'lte'});
    final eventDateFrom = _tryParseDay(fromIso);
    final eventDateTo = _tryParseDay(toIso);

    final sort = query.sorting.isEmpty ? null : query.sorting.first;
    final sortField = sort?.field.trim().isNotEmpty == true
        ? sort!.field.trim()
        : 'createdAt';
    final ascending = sort?.ascending ?? false;

    final page = await _service.query(
      id: id,
      number: number,
      numberContains: numberIsContains,
      statuses: statuses,
      clientDisplayNameContains: clientName,
      eventDateFrom: eventDateFrom,
      eventDateTo: eventDateTo,
      offset: pagination.offset,
      limit: pagination.limit,
      sortField: sortField,
      ascending: ascending,
    );

    if (page.scanCapped) {
      warnings.add(
        'Varredura limitada a ${page.scannedCount} registros (listAll)',
      );
    }

    final records = page.items
        .map((q) => _toRecord(q, query.projection.fields))
        .toList(growable: false);

    final finished = _clock();
    final applied = <AssistantReadFilter>[
      ...query.filters.where((f) => f.isValid),
    ];

    return AssistantReadResult(
      queryId: query.id,
      module: module,
      records: records,
      metadata: AssistantReadMetadata(
        timestamp: finished.toUtc(),
        source: dataSource,
        appliedFilters: applied,
        pagination: pagination,
        executionTimeMs: _elapsed(started, finished),
        totalMatched: page.totalMatched,
        warnings: warnings,
      ),
    );
  }

  static String? _filterValue(
    List<AssistantReadFilter> filters,
    String field, {
    required Set<String> operators,
  }) {
    for (final filter in filters) {
      if (filter.field.trim().toLowerCase() != field) continue;
      if (!operators.contains(filter.operator.trim().toLowerCase())) {
        continue;
      }
      final value = filter.value.trim();
      if (value.isEmpty) return null;
      return value;
    }
    return null;
  }

  static QuoteStatus? _parseStatus(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().toLowerCase();
    for (final status in QuoteStatus.values) {
      if (status.name == normalized) return status;
    }
    return null;
  }

  static DateTime? _tryParseDay(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(iso.trim());
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static AssistantReadRecord _toRecord(Quote quote, List<String> projection) {
    final all = <String, String>{
      'id': quote.id,
      'number': quote.number,
      'status': quote.status.name,
      'clientDisplayName': quote.clientSnapshot.displayName,
      // O valor do orçamento já existe no registro. Ele sai em duas formas de
      // propósito: `totalCents` é o inteiro cru usado pelas regras e pelas
      // comparações (`"450000"` = R$ 4.500,00), e `totalBRL` é o mesmo valor
      // já formatado, para que a resposta ao usuário não dependa de conversão
      // de unidade pelo modelo. Comparar `totalCents` como **string** dá o
      // vencedor errado quando as magnitudes diferem (`"98000"` > `"1200000"`),
      // então a descrição da ferramenta diz explicitamente que é um inteiro em
      // centavos. Nenhum preço de item é exposto aqui (allowlist RC-FIX-003).
      'totalCents': '${quote.totalCents}',
      'totalBRL': QuoteMoneyDisplay.format(quote.totalCents),
      'createdAt': quote.createdAt.toUtc().toIso8601String(),
      'updatedAt': quote.updatedAt.toUtc().toIso8601String(),
      ..._eventAttributes(quote),
      ..._itemAttributes(quote),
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
      id: quote.id,
      displayName: quote.number,
      attributes: attributes,
    );
  }

  /// Allowlisted event/validity attributes for PLAY quote summary (RC-FIX-003).
  static Map<String, String> _eventAttributes(Quote quote) {
    final event = quote.eventSnapshot;
    final out = <String, String>{};
    final name = event.name?.trim();
    if (name != null && name.isNotEmpty) out['eventName'] = name;
    final type = event.type?.trim();
    if (type != null && type.isNotEmpty) out['eventType'] = type;
    final eventDate = event.date;
    if (eventDate != null) {
      out['eventDateIso'] = DateTime(
        eventDate.year,
        eventDate.month,
        eventDate.day,
      ).toIso8601String();
    }
    final validUntil = quote.validUntil;
    if (validUntil != null) {
      out['validUntilIso'] = DateTime(
        validUntil.year,
        validUntil.month,
        validUntil.day,
      ).toIso8601String();
    }
    return out;
  }

  /// Up to 5 line items — name + canonical quantity only (no price/description).
  static Map<String, String> _itemAttributes(Quote quote) {
    final out = <String, String>{};
    final limit = quote.items.length < 5 ? quote.items.length : 5;
    for (var i = 0; i < limit; i++) {
      final item = quote.items[i];
      final name = item.name.trim();
      if (name.isEmpty) continue;
      out['item${i}Name'] = name;
      out['item${i}Quantity'] = _canonicalQuantity(item.quantity);
    }
    return out;
  }

  static String _canonicalQuantity(double quantity) {
    if (quantity == quantity.roundToDouble()) {
      return '${quantity.round()}';
    }
    return '$quantity';
  }

  static int _elapsed(DateTime start, DateTime end) {
    final ms = end.difference(start).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }
}
