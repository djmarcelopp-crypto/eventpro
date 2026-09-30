import '../../../core/utils/interval_merger.dart';
import '../../quotes/models/quote.dart';
import '../../quotes/models/quote_status.dart';
import '../models/logistics_plan_summary.dart';
import '../models/quote_vehicle.dart';
import '../models/vehicle.dart';
import '../models/vehicle_availability.dart';
import '../models/vehicle_availability_summary.dart';
import '../models/vehicle_consuming_quote.dart';
import '../models/vehicle_event_period.dart';
import '../models/vehicle_schedule_conflict.dart';
import '../models/vehicle_status.dart';
import 'vehicle_event_period_resolver.dart';

class _Assignment {
  const _Assignment({
    required this.quote,
    required this.link,
    required this.periods,
  });

  final Quote quote;
  final QuoteVehicle link;

  /// Janelas do vínculo, ordenadas e FUNDIDAS.
  ///
  /// Uma janela para evento contínuo ou para janela planejada de logística
  /// (idêntico a antes da v36); uma por dia em evento por dia. Ver
  /// `IntervalMerger`.
  final List<VehicleEventPeriod> periods;

  DateTime get start => periods.first.start;
}

/// Pure calculator for dynamic vehicle logistics availability.
///
/// Uses [QuoteVehicle] links and logistics periods. Does **not** persist
/// results or mutate [Vehicle.status].
abstract class VehicleAvailabilityCalculator {
  /// Quote statuses that occupy a vehicle for overlapping periods.
  static const consumingStatuses = <QuoteStatus>{
    QuoteStatus.draft,
    QuoteStatus.sent,
    QuoteStatus.approved,
  };

  static const partialOverlapReason =
      'Sobreposição parcial de período com outro orçamento';
  static const totalOverlapReason =
      'Sobreposição total de período com outro orçamento';

  static VehicleAvailabilitySummary summarize(List<VehicleAvailability> items) {
    return VehicleAvailabilitySummary.fromItems(items);
  }

  static LogisticsPlanSummary planSummary(
    List<VehicleAvailability> items, {
    required int plannedFreightCostCents,
  }) {
    return LogisticsPlanSummary.fromAvailability(
      items: items,
      plannedFreightCostCents: plannedFreightCostCents,
    );
  }

  static List<VehicleAvailability> calculateAll({
    required List<Vehicle> vehicles,
    required List<QuoteVehicle> quoteVehicles,
    required List<Quote> quotes,
    VehicleEventPeriod? queryPeriod,
  }) {
    final quotesById = <String, Quote>{
      for (final quote in quotes) quote.id: quote,
    };

    return [
      for (final vehicle in vehicles)
        calculateForVehicle(
          vehicle: vehicle,
          quoteVehicles: quoteVehicles,
          quotesById: quotesById,
          queryPeriod: queryPeriod,
        ),
    ];
  }

  static VehicleAvailability calculateForVehicle({
    required Vehicle vehicle,
    required List<QuoteVehicle> quoteVehicles,
    required Map<String, Quote> quotesById,
    VehicleEventPeriod? queryPeriod,
  }) {
    final assignments = <_Assignment>[];

    for (final link in quoteVehicles) {
      if (link.vehicleId != vehicle.id) {
        continue;
      }
      final quote = quotesById[link.quoteId];
      if (quote == null) {
        continue;
      }
      if (!consumingStatuses.contains(quote.status)) {
        continue;
      }
      final periods = VehicleEventPeriodResolver.resolveAll(
        link: link,
        quote: quote,
      );
      if (periods.isEmpty) {
        continue;
      }
      assignments.add(
        _Assignment(quote: quote, link: link, periods: _mergedPeriods(periods)),
      );
    }

    assignments.sort((a, b) => a.start.compareTo(b.start));

    // Uma entrada por JANELA: uma para o caso contínuo/planejado (como antes da
    // v36), uma por dia em evento por dia.
    final consumingQuotes = [
      for (final assignment in assignments)
        for (final period in assignment.periods)
          VehicleConsumingQuote(
            quoteId: assignment.quote.id,
            quoteNumber: assignment.quote.number,
            eventName: assignment.quote.eventSnapshot.name,
            eventPeriod: period,
            freightCostCents: assignment.link.freightCostCents,
          ),
    ];

    final conflicts = <VehicleScheduleConflict>[];
    for (var i = 0; i < assignments.length; i++) {
      for (var j = i + 1; j < assignments.length; j++) {
        final first = assignments[i];
        final second = assignments[j];
        // UM conflito por PAR de orçamentos, como antes da v36.
        final overlap = _firstOverlap(first, second);
        if (overlap == null) {
          continue;
        }
        final reason = _overlapReason(overlap.$1, overlap.$2);
        conflicts.add(
          VehicleScheduleConflict(
            vehicleId: vehicle.id,
            quoteId: first.quote.id,
            // A janela que de fato colide, não a primeira do evento.
            eventPeriod: overlap.$1,
            reason: reason,
          ),
        );
        conflicts.add(
          VehicleScheduleConflict(
            vehicleId: vehicle.id,
            quoteId: second.quote.id,
            eventPeriod: overlap.$2,
            reason: reason,
          ),
        );
      }
    }

    final relevantAssignments = queryPeriod == null
        ? assignments
        : [
            for (final assignment in assignments)
              if (_overlapsQuery(assignment, queryPeriod)) assignment,
          ];

    final operationallyEligible = vehicle.status == VehicleStatus.available;
    final status = operationallyEligible && relevantAssignments.isEmpty
        ? VehicleAvailabilityStatus.available
        : VehicleAvailabilityStatus.unavailable;

    return VehicleAvailability(
      vehicleId: vehicle.id,
      operationalStatus: vehicle.status,
      status: status,
      consumingQuotes: List<VehicleConsumingQuote>.unmodifiable(
        consumingQuotes,
      ),
      conflicts: List<VehicleScheduleConflict>.unmodifiable(conflicts),
    );
  }

  static bool _periodsOverlap(
    VehicleEventPeriod first,
    VehicleEventPeriod second,
  ) {
    return first.start.isBefore(second.end) && second.start.isBefore(first.end);
  }

  /// Primeiro par de janelas que colide entre dois vínculos, ou `null`.
  static (VehicleEventPeriod, VehicleEventPeriod)? _firstOverlap(
    _Assignment first,
    _Assignment second,
  ) {
    for (final a in first.periods) {
      for (final b in second.periods) {
        if (_periodsOverlap(a, b)) {
          return (a, b);
        }
      }
    }
    return null;
  }

  /// `true` quando alguma janela do vínculo cai na janela consultada.
  static bool _overlapsQuery(
    _Assignment assignment,
    VehicleEventPeriod query,
  ) {
    for (final period in assignment.periods) {
      if (_periodsOverlap(period, query)) {
        return true;
      }
    }
    return false;
  }

  /// Ordena e funde as janelas de um vínculo (ver `IntervalMerger`).
  static List<VehicleEventPeriod> _mergedPeriods(
    List<VehicleEventPeriod> periods,
  ) {
    final merged = IntervalMerger.merge([
      for (final period in periods) (start: period.start, end: period.end),
    ]);
    return List.unmodifiable([
      for (final interval in merged)
        VehicleEventPeriod(start: interval.start, end: interval.end),
    ]);
  }

  static String _overlapReason(
    VehicleEventPeriod first,
    VehicleEventPeriod second,
  ) {
    final firstContainsSecond =
        !first.start.isAfter(second.start) && !first.end.isBefore(second.end);
    final secondContainsFirst =
        !second.start.isAfter(first.start) && !second.end.isBefore(first.end);
    if (firstContainsSecond || secondContainsFirst) {
      return totalOverlapReason;
    }
    return partialOverlapReason;
  }
}
