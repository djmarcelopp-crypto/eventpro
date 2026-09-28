import '../../assistant/domain/play_quote_summary/play_quote_summary.dart';
import '../../assistant/models/assistant_module_data_source.dart';
import '../../assistant/models/assistant_read_intent.dart';
import '../../assistant/models/assistant_read_pagination.dart';
import '../../assistant/models/assistant_read_query.dart';
import '../../assistant/models/assistant_read_record.dart';
import '../../assistant/services/assistant_capabilities.dart';
import '../../assistant/services/local_assistant_read_coordinator.dart';
import '../../assistant/services/local_assistant_read_gateway.dart';
import '../../assistant/services/local_assistant_read_planner.dart';
import '../data/repositories/quote_repository.dart';
import '../models/quote_status.dart';
import '../utils/quote_query_service.dart';
import 'quote_assistant_read_adapter.dart';

/// Quotes-module implementation of [PlayQuoteSummaryPort].
///
/// Uses the AI-008/009 structured read stack. Never returns [Quote] or
/// `quote.id` to PLAY.
class QuotesPlayQuoteSummaryAdapter implements PlayQuoteSummaryPort {
  QuotesPlayQuoteSummaryAdapter({
    required QuoteRepository repository,
    LocalAssistantReadCoordinator? coordinator,
    LocalAssistantReadPlanner? planner,
    DateTime Function()? clock,
    AssistantModuleDataSource dataSource = AssistantModuleDataSource.erp,
  }) : _clock = clock ?? DateTime.now,
       _planner = planner ?? const LocalAssistantReadPlanner(),
       _coordinator =
           coordinator ?? LocalAssistantReadCoordinator(clock: clock),
       _gateway = LocalAssistantReadGateway(
         quoteAdapter: QuoteAssistantReadAdapter(
           QuoteQueryService(repository),
           clock: clock,
           dataSource: dataSource,
         ),
         clock: clock,
       );

  final DateTime Function() _clock;
  final LocalAssistantReadPlanner _planner;
  final LocalAssistantReadCoordinator _coordinator;
  final LocalAssistantReadGateway _gateway;

  @override
  Future<PlayQuoteSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  }) async {
    try {
      if (!capabilities.canPlanStructuredQuoteRead ||
          !capabilities.canExecuteStructuredQuoteRead) {
        return const PlayQuoteSummaryCapabilityDisabled();
      }

      final normalized = publicNumber.trim().toUpperCase();
      if (!isCanonicalQuotePublicNumber(normalized)) {
        return const PlayQuoteSummaryInvalidNumber();
      }

      final planned = _planner.plan(
        ReadQuoteByNumberIntent(normalized),
        requestId: 'play-quote-summary-${_clock().millisecondsSinceEpoch}',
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
        return const PlayQuoteSummaryInternalFallback();
      }

      if (result.records.isEmpty) {
        return PlayQuoteSummaryNotFound(normalized);
      }
      if (result.records.length >= 2) {
        return PlayQuoteSummaryDataIntegrityConflict(normalized);
      }

      final projection = _mapRecord(result.records.single, normalized);
      if (projection == null) {
        return const PlayQuoteSummaryInternalFallback();
      }
      return PlayQuoteSummaryFound(projection);
    } catch (_) {
      return const PlayQuoteSummaryInternalFallback();
    }
  }

  /// Maps allowlisted attributes only. Never exposes record.id.
  static PlayQuoteSummaryProjection? _mapRecord(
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

    final clientRaw = attrs['clientDisplayName']?.trim();
    final eventName = _optional(attrs['eventName']);
    final eventType = _optional(attrs['eventType']);
    final eventDate = _parseDateOnly(attrs['eventDateIso']);
    final validUntil = _parseDateOnly(attrs['validUntilIso']);
    final totalCents = _parseInt(attrs['totalCents']);

    final items = <PlayQuoteSummaryItem>[];
    for (var i = 0; i < 5; i++) {
      final name = _optional(attrs['item${i}Name']);
      final quantity = _optional(attrs['item${i}Quantity']);
      if (name == null || quantity == null) continue;
      items.add(PlayQuoteSummaryItem(name: name, quantity: quantity));
    }

    try {
      return PlayQuoteSummaryProjection(
        publicNumber: number,
        clientName: clientRaw == null || clientRaw.isEmpty ? null : clientRaw,
        eventName: eventName,
        eventType: eventType,
        eventDate: eventDate,
        statusLabelPt: statusLabel,
        validUntil: validUntil,
        totalCents: totalCents,
        items: items,
      );
    } on ArgumentError {
      return null;
    }
  }

  static String? _statusLabelPt(String statusName) {
    for (final status in QuoteStatus.values) {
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

  static int? _parseInt(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return int.tryParse(trimmed);
  }
}
