import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/equipment_status.dart';
import '../utils/equipment_query_service.dart';

/// ERP equipment read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the equipment module; depends on assistant contracts only. Filters:
/// - `status` with `eq` or `in` (status names: available, reserved,
///   maintenance, inactive);
/// - `name` with `contains` (search term over name / serial / barcode).
///
/// Date windows are not applicable to the inventory module: the adapter warns
/// and never fabricates a time-based result.
class EquipmentAssistantReadAdapter implements AssistantReadAdapter {
  EquipmentAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final EquipmentQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  @override
  String get name => 'EquipmentAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.equipment;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.equipment;
  }

  @override
  Future<AssistantReadResult> execute(AssistantReadQuery query) async {
    final started = _clock();
    final pagination = query.pagination.clampToMax();
    final warnings = <String>[];

    final statusName = _filterValue(
      query.filters,
      'status',
      operators: const {'eq'},
    );
    final statusNames = _filterValue(
      query.filters,
      'status',
      operators: const {'in'},
    );
    final searchTerm = _filterValue(
      query.filters,
      'name',
      operators: const {'contains'},
    );

    if (_hasWindowFilters(query.filters)) {
      warnings.add('Janela de datas ignorada para o módulo Estoque');
    }

    final page = await _service.query(
      status: _parseStatus(statusName),
      statuses: _parseStatuses(statusNames),
      searchTerm: searchTerm,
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

  /// Allowlisted attributes only. Never exposes the ERP id, photo reference
  /// or internal timestamps.
  static AssistantReadRecord _toRecord(EquipmentQueryItem item) {
    final equipment = item.equipment;
    final availability = item.availability;
    final code = item.code;
    final category = item.categoryName?.trim();
    final serial = equipment.serialNumber?.trim();
    return AssistantReadRecord(
      id: equipment.id,
      displayName: equipment.name,
      attributes: {
        'name': equipment.name,
        if (code != null && code.isNotEmpty) 'code': code,
        if (serial != null && serial.isNotEmpty) 'serialNumber': serial,
        if (category != null && category.isNotEmpty) 'category': category,
        'status': equipment.status.name,
        'totalQuantity': '${equipment.totalQuantity}',
        'inMaintenance': '${equipment.isInMaintenance}',
        if (availability != null)
          'availableQuantity': '${availability.availableQuantity}',
        if (availability != null) 'level': availability.level.name,
      },
    );
  }

  static EquipmentStatus? _parseStatus(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    for (final status in EquipmentStatus.values) {
      if (status.name == value.trim().toLowerCase()) return status;
    }
    return null;
  }

  static Set<EquipmentStatus>? _parseStatuses(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final statuses = <EquipmentStatus>{};
    for (final part in value.split(',')) {
      final parsed = _parseStatus(part.trim());
      if (parsed != null) statuses.add(parsed);
    }
    return statuses.isEmpty ? null : statuses;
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
