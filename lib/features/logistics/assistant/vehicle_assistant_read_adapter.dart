import '../../assistant/domain/read/assistant_read_adapter.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_filter.dart';
import '../../assistant/models/assistant_read_metadata.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/models/assistant_read_result.dart';
import '../models/vehicle_status.dart';
import '../utils/vehicle_query_service.dart';

/// ERP logistics/fleet read adapter — interprets generic [AssistantReadQuery].
///
/// Lives in the logistics module; depends on assistant contracts only. Filters:
/// - `status` with `eq` or `in` (status names: available, maintenance,
///   unavailable, inactive);
/// - `plate` with `contains` (search term over plate / description); `name`
///   with `contains` is accepted as an alias, since the catalogue phrases the
///   lookup as a name search.
///
/// Date windows are not applicable to a fleet listing: the adapter warns and
/// never fabricates a time-based result.
///
/// CP-5 is read-only. There is no vehicle write adapter, by design: the
/// assistant never registers a vehicle, changes its status nor assigns it to a
/// quote.
class VehicleAssistantReadAdapter implements AssistantReadAdapter {
  VehicleAssistantReadAdapter(
    this._service, {
    DateTime Function()? clock,
    this.dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now;

  final VehicleQueryService _service;
  final DateTime Function() _clock;
  final AssistantModuleDataSource dataSource;

  @override
  String get name => 'VehicleAssistantReadAdapter';

  @override
  String get module => AssistantReadModules.vehicle;

  @override
  bool supports(AssistantReadQuery query) {
    return query.module == AssistantReadModules.vehicle;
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
    final statuses = <VehicleStatus>{};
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
    final searchTerm =
        _filterValue(query.filters, 'plate', operators: const {'contains'}) ??
        _filterValue(query.filters, 'name', operators: const {'contains'});

    if (_hasWindowFilters(query.filters)) {
      warnings.add('Janela de datas ignorada para o módulo Logística');
    }

    final page = await _service.query(
      statuses: statuses.isEmpty ? null : statuses,
      plateContains: searchTerm,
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

  /// Allowlisted attributes only. Never exposes the raw `vehicleTypeId` nor
  /// internal administrative notes.
  static AssistantReadRecord _toRecord(
    VehicleQueryItem item,
    List<String> projection,
  ) {
    final vehicle = item.vehicle;
    final type = item.typeName?.trim();
    final all = <String, String>{
      'plate': vehicle.plate,
      if (type != null && type.isNotEmpty) 'type': type,
      'status': vehicle.status.name,
      'payloadCapacityKg': '${vehicle.payloadCapacityKg}',
      'volumeCapacityM3': '${vehicle.volumeCapacityM3}',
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
      id: vehicle.id,
      displayName: vehicle.plate,
      attributes: attributes,
    );
  }

  static VehicleStatus? _parseStatus(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    for (final status in VehicleStatus.values) {
      if (status.name == value.trim().toLowerCase()) return status;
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
