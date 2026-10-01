import '../../assistant/domain/play_revenue_forecast/play_revenue_forecast_contract.dart';
import '../../quotes/data/repositories/quote_repository.dart';
import '../data/repositories/contract_event_snapshot_repository.dart';
import '../models/contract.dart';
import '../models/contract_status.dart';
import 'contract_query_service.dart';

/// Read-only consolidation of "faturamento previsto" over signed contracts.
///
/// **Definition (Product Owner, CP-6):** the forecast is the sum of the values
/// of the **signed contracts** whose event falls inside the consulted period.
/// Approved quotes and issued invoices are deliberately excluded, and the
/// Financial module is not read at all.
///
/// Reuses the existing [ContractQueryService] for the signed listing (the same
/// bounded scan and pagination the assistant already applies) and adds only the
/// join the conversation needs:
///
/// 1. `ContractEventSnapshot.date`/`endDate` — places the event in time. A
///    multi-day event counts when **any** of its days falls in the period.
/// 2. `Quote.totalCents` — the contract's own value. This is the *originating
///    quote's* value: the contract has no monetary field of its own, so nothing
///    is invented.
///
/// Never writes: it uses read methods only. A signed contract that cannot be
/// placed in time or priced is **not** silently dropped from an exact total —
/// it is reported as unpriced so the reply can say the number is partial.
class ContractRevenueForecastService {
  ContractRevenueForecastService({
    required ContractQueryService contractQueryService,
    required ContractEventSnapshotRepository snapshotRepository,
    required QuoteRepository quoteRepository,
  }) : _contracts = contractQueryService,
       _snapshots = snapshotRepository,
       _quotes = quoteRepository;

  final ContractQueryService _contracts;
  final ContractEventSnapshotRepository _snapshots;
  final QuoteRepository _quotes;

  /// Signed contracts with an event overlapping `[from, to]`.
  ///
  /// [from] and [to] are inclusive dates.
  Future<ContractRevenueForecastPage> forecast({
    required DateTime from,
    required DateTime to,
  }) async {
    final start = _dateOnly(from);
    final end = _dateOnly(to);
    if (end.isBefore(start)) {
      return const ContractRevenueForecastPage.invalidPeriod();
    }

    final page = await _contracts.query(
      statuses: const {ContractStatus.signed},
      offset: 0,
      limit: ContractQueryService.defaultMaxScan,
    );

    final contracts = <PlayRevenueForecastContract>[];
    var unpriced = 0;
    for (final contract in page.items) {
      final eventWindow = await _eventWindow(contract);
      if (eventWindow == null) {
        // Signed, but no frozen event to place in time: counting it would mean
        // guessing the window, so it is reported instead.
        unpriced++;
        continue;
      }
      if (eventWindow.end.isBefore(start) || eventWindow.start.isAfter(end)) {
        continue;
      }
      final totalCents = await _quoteTotalCents(contract);
      if (totalCents == null) {
        unpriced++;
        continue;
      }
      contracts.add(
        PlayRevenueForecastContract(
          eventDate: eventWindow.start,
          totalCents: totalCents,
          publicNumber: _canonicalNumber(contract.contractNumber),
        ),
      );
    }

    // Deterministic order: by event date, then by public number.
    contracts.sort((a, b) {
      final byDate = a.eventDate.compareTo(b.eventDate);
      if (byDate != 0) return byDate;
      return (a.publicNumber ?? '').compareTo(b.publicNumber ?? '');
    });

    return ContractRevenueForecastPage(
      contracts: contracts,
      unpricedContractCount: unpriced,
      scanCapped: page.scanCapped,
    );
  }

  /// The event's occupied days, or null when the contract has no snapshot/date.
  Future<({DateTime start, DateTime end})?> _eventWindow(
    Contract contract,
  ) async {
    final snapshot = await _snapshots.findByContractId(contract.id);
    final start = snapshot?.date;
    if (start == null) return null;
    final end = snapshot?.endDate ?? start;
    final startDay = _dateOnly(start);
    final endDay = _dateOnly(end);
    if (endDay.isBefore(startDay)) {
      return (start: startDay, end: startDay);
    }
    return (start: startDay, end: endDay);
  }

  Future<int?> _quoteTotalCents(Contract contract) async {
    final quoteId = contract.quoteId.trim();
    if (quoteId.isEmpty) return null;
    final quote = await _quotes.findById(quoteId);
    return quote?.totalCents;
  }

  /// `CTR-AAAA-NNNN` or null. A malformed stored number is never reshaped.
  static String? _canonicalNumber(String raw) {
    final match = RegExp(
      r'^CTR-(\d{4})-(\d{4})$',
    ).firstMatch(raw.trim().toUpperCase());
    return match?.group(0);
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}

/// Outcome of a revenue-forecast consolidation.
class ContractRevenueForecastPage {
  const ContractRevenueForecastPage({
    required this.contracts,
    required this.unpricedContractCount,
    required this.scanCapped,
  }) : invalidPeriod = false;

  const ContractRevenueForecastPage.invalidPeriod()
    : contracts = const [],
      unpricedContractCount = 0,
      scanCapped = false,
      invalidPeriod = true;

  final List<PlayRevenueForecastContract> contracts;
  final int unpricedContractCount;
  final bool scanCapped;

  /// True only for the [ContractRevenueForecastPage.invalidPeriod] sentinel.
  final bool invalidPeriod;
}
