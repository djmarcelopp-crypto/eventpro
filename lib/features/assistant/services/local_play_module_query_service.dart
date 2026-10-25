import '../domain/play_module_query/play_module_query.dart';
import '../models/assistant_read_filter.dart';
import '../models/assistant_read_query.dart';
import '../models/assistant_read_record.dart';
import 'assistant_capabilities.dart';
import 'local_assistant_read_coordinator.dart';
import 'local_assistant_read_gateway.dart';

/// PLAY multi-module query service — read-only structured reads for the
/// AI Orchestrator.
///
/// Translates [PlayModuleQueryRequest] into an [AssistantReadQuery], dispatches
/// through the coordinator/gateway and maps the result back to allowlisted
/// PLAY records (never exposing ERP ids). Never mutates the ERP.
class LocalPlayModuleQueryService implements PlayModuleQueryPort {
  LocalPlayModuleQueryService({
    LocalAssistantReadCoordinator? coordinator,
    LocalAssistantReadGateway? gateway,
    DateTime Function()? clock,
  }) : _coordinator =
           coordinator ?? LocalAssistantReadCoordinator(clock: clock),
       _gateway = gateway ?? LocalAssistantReadGateway(clock: clock),
       _clock = clock ?? DateTime.now;

  final LocalAssistantReadCoordinator _coordinator;
  final LocalAssistantReadGateway? _gateway;
  final DateTime Function() _clock;

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    try {
      if (!_capabilityFor(request.module, capabilities)) {
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.capabilityDisabled,
        );
      }

      final gateway = _gateway;
      if (gateway == null ||
          gateway.adapterFor(request.module.readModule) == null) {
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.internalFallback,
          failureMessage:
              'Adapter de leitura indisponível para ${request.module.name}',
        );
      }

      if (!request.pagination.isValid) {
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.invalidRequest,
          failureMessage: 'Paginação inválida para a consulta',
        );
      }

      final query = _buildQuery(request);
      final result = await _coordinator.execute(
        query: query,
        capabilities: capabilities,
        gateway: gateway,
      );

      if (!result.valid) {
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.internalFallback,
          failureMessage: result.failureMessage,
          warnings: result.metadata.warnings,
        );
      }

      final warnings = result.metadata.warnings;
      final scanCapped = warnings.any((w) => w.contains('Varredura limitada'));
      if (result.records.isEmpty) {
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.notFound,
          totalMatched: result.metadata.totalMatched,
          scanCapped: scanCapped,
          warnings: warnings,
        );
      }

      return PlayModuleQueryResult(
        module: request.module,
        kind: PlayModuleQueryResultKind.found,
        records: result.records.map(_mapRecord).toList(growable: false),
        totalMatched: result.metadata.totalMatched,
        scanCapped: scanCapped,
        warnings: warnings,
      );
    } catch (_) {
      return PlayModuleQueryResult(
        module: request.module,
        kind: PlayModuleQueryResultKind.internalFallback,
        failureMessage: 'Falha interna na consulta do módulo',
      );
    }
  }

  AssistantReadQuery _buildQuery(PlayModuleQueryRequest request) {
    final timestamp = _clock();
    final filters = <AssistantReadFilter>[
      ...request.filters,
      if (request.windowFrom != null)
        AssistantReadFilter(
          field: 'from',
          operator: 'gte',
          value: _iso(request.windowFrom!),
        ),
      if (request.windowTo != null)
        AssistantReadFilter(
          field: 'to',
          operator: 'lte',
          value: _iso(request.windowTo!),
        ),
    ];
    final id = 'play-mq-${timestamp.millisecondsSinceEpoch}';
    return AssistantReadQuery(
      id: id,
      requestId: id,
      module: request.module.readModule,
      filters: filters,
      projection: request.projection,
      sorting: request.sorting,
      pagination: request.pagination,
    );
  }

  static bool _capabilityFor(
    PlayModule module,
    AssistantCapabilities capabilities,
  ) {
    return switch (module) {
      PlayModule.client => capabilities.canExecuteStructuredClientRead,
      PlayModule.agenda => capabilities.canExecuteStructuredAgendaRead,
      PlayModule.quote => capabilities.canExecuteStructuredQuoteRead,
      PlayModule.equipment => capabilities.canExecuteStructuredEquipmentRead,
      PlayModule.contract => capabilities.canExecuteStructuredContractRead,
      PlayModule.operationalLot =>
        capabilities.canExecuteStructuredOperationalLotRead,
      PlayModule.vehicle => capabilities.canExecuteStructuredVehicleRead,
      PlayModule.catalog => capabilities.canExecuteStructuredCatalogRead,
      _ => false,
    };
  }

  /// Allowlisted mapping — drops the ERP id.
  static PlayModuleQueryRecord _mapRecord(AssistantReadRecord record) {
    return PlayModuleQueryRecord(
      displayName: record.displayName,
      attributes: record.attributes,
    );
  }

  static String _iso(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
