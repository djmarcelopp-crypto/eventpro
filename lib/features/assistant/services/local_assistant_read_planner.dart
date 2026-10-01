import '../domain/read/assistant_read_planner.dart';
import '../models/assistant_read_filter.dart';
import '../models/assistant_read_intent.dart';
import '../models/assistant_read_pagination.dart';
import '../models/assistant_read_query.dart';
import '../models/assistant_read_sort.dart';
import '../models/assistant_read_status_lexicon.dart';

/// Builds [AssistantReadQuery] from deterministic read intents.
class LocalAssistantReadPlanner implements AssistantReadPlanner {
  const LocalAssistantReadPlanner();

  @override
  AssistantReadQuery plan(
    AssistantReadIntent intent, {
    required String requestId,
    String? queryId,
  }) {
    final id = queryId ?? 'rquery-$requestId';
    return switch (intent) {
      ReadQuoteByIdIntent(:final quoteId) => _query(
        id: id,
        requestId: requestId,
        filters: [
          AssistantReadFilter(field: 'id', operator: 'eq', value: quoteId),
        ],
        limit: 1,
      ),
      ReadQuoteByNumberIntent(:final number) => _query(
        id: id,
        requestId: requestId,
        filters: [
          AssistantReadFilter(
            field: 'number',
            operator: number.contains('ORC-') ? 'eq' : 'contains',
            value: number,
          ),
        ],
        limit: 5,
      ),
      ReadQuoteByCustomerIntent(:final customerName) => _query(
        id: id,
        requestId: requestId,
        filters: [
          AssistantReadFilter(
            field: 'clientDisplayName',
            operator: 'contains',
            value: customerName,
          ),
        ],
        limit: AssistantReadPagination.defaultLimit,
      ),
      ReadRecentQuotesIntent(:final limit) => _query(
        id: id,
        requestId: requestId,
        filters: const [],
        limit: _clampLimit(limit),
      ),
      ReadQuoteSummaryIntent(:final statusToken) => _query(
        id: id,
        requestId: requestId,
        filters: _statusFilters(statusToken),
        limit: AssistantReadPagination.maxLimit,
      ),
      ReadQuotesIntent(:final statusToken, :final limit) => _query(
        id: id,
        requestId: requestId,
        filters: _statusFilters(statusToken),
        limit: _clampLimit(limit ?? AssistantReadPagination.defaultLimit),
      ),
      // CP-4 — Contratos. Same planner, different module + capability. The
      // filters reuse `_statusFilters`; the contract adapter is the one that
      // decides which tokens it recognises.
      ReadContractsIntent(:final statusToken, :final limit) => _query(
        id: id,
        requestId: requestId,
        filters: _statusFilters(statusToken),
        limit: _clampLimit(limit ?? AssistantReadPagination.defaultLimit),
        module: AssistantReadModules.contract,
        capability: AssistantReadCapabilities.structuredContractRead,
      ),
      ReadContractByNumberIntent(:final number) => _query(
        id: id,
        requestId: requestId,
        filters: [
          AssistantReadFilter(
            field: 'number',
            operator: number.toUpperCase().contains('CTR-') ? 'eq' : 'contains',
            value: number,
          ),
        ],
        limit: 5,
        module: AssistantReadModules.contract,
        capability: AssistantReadCapabilities.structuredContractRead,
      ),
      // CP-5 — Operações (lotes). Same planner, different module + capability.
      // Status arrives as a canonical enum name (see [ReadOperationalLotsIntent]).
      ReadOperationalLotsIntent(:final statusName, :final limit) => _query(
        id: id,
        requestId: requestId,
        filters: _canonicalStatusFilters(statusName),
        limit: _clampLimit(limit ?? AssistantReadPagination.defaultLimit),
        module: AssistantReadModules.operationalLot,
        capability: AssistantReadCapabilities.structuredOperationalLotRead,
      ),
      ReadOperationalLotByNumberIntent(:final number) => _query(
        id: id,
        requestId: requestId,
        filters: [
          AssistantReadFilter(
            field: 'number',
            operator: number.toUpperCase().contains('LOT-') ? 'eq' : 'contains',
            value: number,
          ),
        ],
        limit: 5,
        module: AssistantReadModules.operationalLot,
        capability: AssistantReadCapabilities.structuredOperationalLotRead,
      ),
      // CP-5 — Logística (frota).
      ReadVehiclesIntent(:final statusName, :final limit) => _query(
        id: id,
        requestId: requestId,
        filters: _canonicalStatusFilters(statusName),
        limit: _clampLimit(limit ?? AssistantReadPagination.defaultLimit),
        module: AssistantReadModules.vehicle,
        capability: AssistantReadCapabilities.structuredVehicleRead,
      ),
      ReadVehicleByPlateIntent(:final plate) => _query(
        id: id,
        requestId: requestId,
        filters: [
          AssistantReadFilter(field: 'plate', operator: 'contains', value: plate),
        ],
        limit: 5,
        module: AssistantReadModules.vehicle,
        capability: AssistantReadCapabilities.structuredVehicleRead,
        sortField: 'plate',
      ),
    };
  }

  static AssistantReadQuery _query({
    required String id,
    required String requestId,
    required List<AssistantReadFilter> filters,
    required int limit,
    String module = AssistantReadModules.quote,
    String capability = AssistantReadCapabilities.structuredQuoteRead,
    String sortField = 'createdAt',
  }) {
    return AssistantReadQuery(
      id: id,
      requestId: requestId,
      module: module,
      filters: filters,
      sorting: [AssistantReadSort(field: sortField, ascending: false)],
      pagination: AssistantReadPagination(offset: 0, limit: _clampLimit(limit)),
      requiredCapabilities: {capability},
    );
  }

  static List<AssistantReadFilter> _statusFilters(String? token) {
    if (token == null || token.trim().isEmpty) return const [];
    final statuses = AssistantReadStatusLexicon.resolveStatuses(token);
    if (statuses == null || statuses.isEmpty) return const [];
    if (statuses.length == 1) {
      return [
        AssistantReadFilter(
          field: 'status',
          operator: 'eq',
          value: statuses.single,
        ),
      ];
    }
    return [
      AssistantReadFilter(
        field: 'status',
        operator: 'in',
        value: statuses.join(','),
      ),
    ];
  }

  /// CP-5 — canonical (already-resolved) status filter.
  ///
  /// The lot/vehicle intents carry the enum name directly, so this never
  /// consults the shared quote-centric lexicon.
  static List<AssistantReadFilter> _canonicalStatusFilters(String? statusName) {
    if (statusName == null || statusName.trim().isEmpty) return const [];
    return [
      AssistantReadFilter(field: 'status', operator: 'eq', value: statusName.trim()),
    ];
  }

  static int _clampLimit(int limit) {
    if (limit < 1) return 1;
    if (limit > AssistantReadPagination.maxLimit) {
      return AssistantReadPagination.maxLimit;
    }
    return limit;
  }
}
