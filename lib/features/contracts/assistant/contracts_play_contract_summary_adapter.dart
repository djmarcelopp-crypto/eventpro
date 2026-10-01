import '../../assistant/domain/play_contract_summary/play_contract_summary.dart';
import '../../assistant/domain/play_quote_summary/quote_public_number.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_intent.dart';
import '../../assistant/models/assistant_read_pagination.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/services/assistant_capabilities.dart';
import '../../assistant/services/local_assistant_read_coordinator.dart';
import '../../assistant/services/local_assistant_read_gateway.dart';
import '../../assistant/services/local_assistant_read_planner.dart';
import '../data/repositories/contract_repository.dart';
import '../models/contract_status.dart';
import '../utils/contract_query_service.dart';
import 'contract_assistant_read_adapter.dart';

/// Contracts-module implementation of [PlayContractSummaryPort].
///
/// Mirrors `QuotesPlayQuoteSummaryAdapter`. Uses the AI-008/009 structured read
/// stack and never returns [Contract], `contract.id` or `contract.filePath` to
/// PLAY.
class ContractsPlayContractSummaryAdapter implements PlayContractSummaryPort {
  ContractsPlayContractSummaryAdapter({
    required ContractRepository repository,
    LocalAssistantReadCoordinator? coordinator,
    LocalAssistantReadPlanner? planner,
    QuoteNumberResolver? quoteNumberResolver,
    DateTime Function()? clock,
    AssistantModuleDataSource dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now,
       _planner = planner ?? const LocalAssistantReadPlanner(),
       _coordinator =
           coordinator ?? LocalAssistantReadCoordinator(clock: clock),
       _gateway = LocalAssistantReadGateway(
         additionalAdapters: {
           AssistantReadModules.contract: ContractAssistantReadAdapter(
             ContractQueryService(repository),
             clock: clock,
             dataSource: dataSource,
             quoteNumberResolver: quoteNumberResolver,
           ),
         },
         clock: clock,
       );

  final DateTime Function() _clock;
  final LocalAssistantReadPlanner _planner;
  final LocalAssistantReadCoordinator _coordinator;
  final LocalAssistantReadGateway _gateway;

  @override
  Future<PlayContractSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  }) async {
    try {
      // Read-only gate. There is no write capability to check.
      if (!capabilities.canExecuteStructuredContractRead) {
        return const PlayContractSummaryCapabilityDisabled();
      }

      final normalized = publicNumber.trim().toUpperCase();
      if (!isCanonicalContractPublicNumber(normalized)) {
        return const PlayContractSummaryInvalidNumber();
      }

      final planned = _planner.plan(
        ReadContractByNumberIntent(normalized),
        requestId: 'play-contract-summary-${_clock().millisecondsSinceEpoch}',
      );
      final query = AssistantReadQuery(
        id: planned.id,
        requestId: planned.requestId,
        module: planned.module,
        filters: planned.filters,
        projection: planned.projection,
        sorting: planned.sorting,
        pagination: const AssistantReadPagination(offset: 0, limit: 2),
        requiredCapabilities: planned.requiredCapabilities,
      );

      final result = await _coordinator.execute(
        query: query,
        capabilities: capabilities,
        gateway: _gateway,
      );

      if (!result.valid) {
        return const PlayContractSummaryInternalFallback();
      }

      if (result.records.isEmpty) {
        return PlayContractSummaryNotFound(normalized);
      }
      if (result.records.length >= 2) {
        return PlayContractSummaryDataIntegrityConflict(normalized);
      }

      final projection = _mapRecord(result.records.single, normalized);
      if (projection == null) {
        return const PlayContractSummaryInternalFallback();
      }
      return PlayContractSummaryFound(projection);
    } catch (_) {
      return const PlayContractSummaryInternalFallback();
    }
  }

  /// Maps allowlisted attributes only. Never exposes `record.id`.
  static PlayContractSummaryProjection? _mapRecord(
    AssistantReadRecord record,
    String expectedNumber,
  ) {
    final attrs = record.attributes;
    final number = (attrs['number'] ?? record.displayName).trim().toUpperCase();
    if (number != expectedNumber) {
      return null;
    }

    final statusName = attrs['status']?.trim();
    if (statusName == null || statusName.isEmpty) {
      return null;
    }
    final statusLabel = _statusLabelPt(statusName);
    if (statusLabel == null) {
      return null;
    }

    // A quote number that is not canonical is dropped rather than failing the
    // whole lookup — the contract itself is still valid.
    final rawQuoteNumber = _optional(attrs['quoteNumber']);
    final quoteNumber =
        rawQuoteNumber != null && isCanonicalQuotePublicNumber(rawQuoteNumber)
        ? rawQuoteNumber
        : null;

    try {
      return PlayContractSummaryProjection(
        publicNumber: number,
        statusLabelPt: statusLabel,
        quoteNumber: quoteNumber,
        createdAt: _parseDateOnly(attrs['createdAt']),
        expiresAt: _parseDateOnly(attrs['expiresAt']),
        signedAt: _parseDateOnly(attrs['signedAt']),
      );
    } on ArgumentError {
      return null;
    }
  }

  static String? _statusLabelPt(String statusName) {
    for (final status in ContractStatus.values) {
      if (status.name == statusName) return status.label;
    }
    return null;
  }

  static String? _optional(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static DateTime? _parseDateOnly(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
}
