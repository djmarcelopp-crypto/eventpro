import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/contract.dart';
import '../models/contract_status.dart';
import '../utils/contract_query_service.dart';

/// Resolves the public-facing number of the quote a contract belongs to.
///
/// Injected by the composition root so the contracts module never imports the
/// quotes data layer. Returning null simply omits the attribute.
typedef QuoteNumberResolver = Future<String?> Function(String quoteId);

/// ERP contract read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the contracts module; depends on assistant contracts only.
/// Mirrors `QuoteAssistantReadAdapter`.
///
/// READ-ONLY. The adapter never calls `insert`, `update` or `delete`, and it
/// never exposes `contract.filePath`, `contract.templateId` or
/// `contract.quoteId`.
class ContractAssistantReadAdapter implements AssistantReadAdapter {
  ContractAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
    this.quoteNumberResolver,
  }) : _clock = clock ?? DateTime.now;

  final ContractQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;
  final QuoteNumberResolver? quoteNumberResolver;

  @override
  String get name => 'ContractAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.contract;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.contract;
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
    final statuses = <ContractStatus>{};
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

    final quoteId = _filterValue(query.filters, 'quoteid', operators: const {
      'eq',
    });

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
      quoteId: quoteId,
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

    final projection = query.projection.fields;
    final records = <AssistantReadRecord>[];
    for (final contract in page.items) {
      records.add(await _toRecord(contract, projection));
    }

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

  static ContractStatus? _parseStatus(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().toLowerCase();
    for (final status in ContractStatus.values) {
      if (status.name == normalized) return status;
    }
    return null;
  }

  static String _isoDate(DateTime value) => value.toUtc().toIso8601String();

  Future<AssistantReadRecord> _toRecord(
    Contract contract,
    List<String> projection,
  ) async {
    // Allowlisted attributes only. `filePath`, `templateId` and the internal
    // `quoteId` are deliberately absent; the quote is identified to the user by
    // its public number instead.
    final all = <String, String>{
      'id': contract.id,
      'number': contract.contractNumber,
      'status': contract.status.name,
      'createdAt': _isoDate(contract.createdAt),
      'updatedAt': _isoDate(contract.updatedAt),
      if (contract.generatedAt != null)
        'generatedAt': _isoDate(contract.generatedAt!),
      if (contract.sentAt != null) 'sentAt': _isoDate(contract.sentAt!),
      if (contract.signedAt != null) 'signedAt': _isoDate(contract.signedAt!),
      if (contract.expiresAt != null) 'expiresAt': _isoDate(contract.expiresAt!),
    };

    final resolver = quoteNumberResolver;
    if (resolver != null) {
      final quoteNumber = await resolver(contract.quoteId);
      final trimmed = quoteNumber?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        all['quoteNumber'] = trimmed.toUpperCase();
      }
    }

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
      id: contract.id,
      displayName: contract.contractNumber,
      attributes: attributes,
    );
  }

  static int _elapsed(DateTime start, DateTime end) {
    final ms = end.difference(start).inMilliseconds;
    return ms < 0 ? 0 : ms;
  }
}
