import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/client.dart';
import '../utils/client_query_service.dart';

/// ERP client read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the clients module; depends on assistant contracts only.
class ClientAssistantReadAdapter implements AssistantReadAdapter {
  ClientAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final ClientQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  @override
  String get name => 'ClientAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.client;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.client;
  }

  @override
  Future<AssistantReadResult> execute(AssistantReadQuery query) async {
    final started = _clock();
    final pagination = query.pagination.clampToMax();
    final warnings = <String>[];

    final id = _filterValue(query.filters, 'id', operators: const {'eq'});
    final nameContains = _filterValue(
      query.filters,
      'name',
      operators: const {'contains'},
    );

    if (nameContains == null && _hasWindowFilters(query.filters)) {
      warnings.add('Janela de datas ignorada para o módulo clientes');
    }

    final sort = query.sorting.isEmpty ? null : query.sorting.first;
    final sortField = sort?.field.trim().isNotEmpty == true
        ? sort!.field.trim()
        : 'createdAt';
    final ascending = sort?.ascending ?? false;

    final page = await _service.query(
      id: id,
      nameContains: nameContains,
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

  /// Allowlisted attributes only. Never exposes `id` or `internalNotes`.
  static AssistantReadRecord _toRecord(Client client) {
    final address = client.address;
    return AssistantReadRecord(
      id: client.id,
      displayName: client.name,
      attributes: {
        'name': client.name,
        if (client.tradeName != null && client.tradeName!.trim().isNotEmpty)
          'tradeName': client.tradeName!,
        if (client.phone != null && client.phone!.trim().isNotEmpty)
          'phone': client.phone!,
        if (client.whatsApp != null && client.whatsApp!.trim().isNotEmpty)
          'whatsApp': client.whatsApp!,
        if (client.email != null && client.email!.trim().isNotEmpty)
          'email': client.email!,
        if (client.document != null && client.document!.trim().isNotEmpty)
          'document': client.document!,
        'type': client.type.name,
        if (address != null &&
            address.city != null &&
            address.city!.trim().isNotEmpty)
          'city': address.city!.trim(),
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
