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
/// it is reported so the reply can name what blocked the number.
///
/// The two ways a contract can be unresolved are counted **separately** on
/// purpose: one is known to belong to the period, the other cannot be placed in
/// time at all. Collapsing them would let an unrelated undated contract turn a
/// legitimate "R$ 0,00" into a fake failure.
class ContractRevenueForecastService {
  ContractRevenueForecastService({
    required ContractQueryService contractQueryService,
    required ContractEventSnapshotRepository snapshotRepository,
    required QuoteRepository quoteRepository,
  }) : _contracts = contractQueryService,
       _snapshots = snapshotRepository,
       _quotes = quoteRepository;

  /// Signed contracts read concurrently per batch. Bounded so a large signed set
  /// does not open hundreds of simultaneous reads, and batched so a turn does
  /// not pay one round-trip per contract (each contract needs a snapshot read
  /// plus a quote read).
  static const int readBatchSize = 25;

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
    var unpricedInPeriod = 0;
    var undated = 0;

    for (var index = 0; index < page.items.length; index += readBatchSize) {
      final batch = page.items.skip(index).take(readBatchSize).toList(
        growable: false,
      );
      final resolutions = await Future.wait(
        batch.map((contract) => _resolve(contract, start: start, end: end)),
      );
      for (final resolution in resolutions) {
        switch (resolution) {
          case _PricedContract(:final contract):
            contracts.add(contract);
          case _UnpricedInPeriod():
            unpricedInPeriod++;
          case _UndatedContract():
            undated++;
          case _OutsidePeriod():
            break;
        }
      }
    }

    // Deterministic order: by event date, then by public number. The batches run
    // concurrently for latency only — the answer never depends on their order.
    contracts.sort((a, b) {
      final byDate = a.eventDate.compareTo(b.eventDate);
      if (byDate != 0) return byDate;
      return (a.publicNumber ?? '').compareTo(b.publicNumber ?? '');
    });

    return ContractRevenueForecastPage(
      contracts: contracts,
      unpricedInPeriodCount: unpricedInPeriod,
      undatedContractCount: undated,
      scanCapped: page.scanCapped,
    );
  }

  /// Classifies one signed contract against the period.
  ///
  /// The order of the checks is the rule: a contract is only counted as
  /// "unpriced in period" **after** it is known to be inside the period, so a
  /// contract in another window can never add noise to this answer.
  Future<_ContractResolution> _resolve(
    Contract contract, {
    required DateTime start,
    required DateTime end,
  }) async {
    final window = await _eventWindow(contract);
    if (window == null) return const _UndatedContract();
    if (window.end.isBefore(start) || window.start.isAfter(end)) {
      return const _OutsidePeriod();
    }
    final totalCents = await _quoteTotalCents(contract);
    if (totalCents == null) return const _UnpricedInPeriod();
    return _PricedContract(
      PlayRevenueForecastContract(
        eventDate: window.start,
        totalCents: totalCents,
        publicNumber: _canonicalNumber(contract.contractNumber),
      ),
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

/// How one signed contract ended up relative to the consulted period.
sealed class _ContractResolution {
  const _ContractResolution();
}

/// Inside the period and priced — the only shape that reaches the sum.
final class _PricedContract extends _ContractResolution {
  const _PricedContract(this.contract);

  final PlayRevenueForecastContract contract;
}

/// Inside the period, but the value could not be resolved.
final class _UnpricedInPeriod extends _ContractResolution {
  const _UnpricedInPeriod();
}

/// No event date at all: cannot be placed in the period.
final class _UndatedContract extends _ContractResolution {
  const _UndatedContract();
}

/// Real event, but in another window. Contributes nothing — not even a warning.
final class _OutsidePeriod extends _ContractResolution {
  const _OutsidePeriod();
}

/// Outcome of a revenue-forecast consolidation.
class ContractRevenueForecastPage {
  const ContractRevenueForecastPage({
    required this.contracts,
    required this.unpricedInPeriodCount,
    required this.undatedContractCount,
    required this.scanCapped,
  }) : invalidPeriod = false;

  const ContractRevenueForecastPage.invalidPeriod()
    : contracts = const [],
      unpricedInPeriodCount = 0,
      undatedContractCount = 0,
      scanCapped = false,
      invalidPeriod = true;

  final List<PlayRevenueForecastContract> contracts;

  /// Signed contracts inside the period whose value is unknown.
  final int unpricedInPeriodCount;

  /// Signed contracts with no event date at all.
  final int undatedContractCount;

  final bool scanCapped;

  /// True only for the [ContractRevenueForecastPage.invalidPeriod] sentinel.
  final bool invalidPeriod;
}
