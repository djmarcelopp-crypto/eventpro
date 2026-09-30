import '../../quotes/models/quote.dart';
import '../../quotes/models/quote_event_snapshot.dart';
import '../../quotes/utils/event_day_span_builder.dart';
import '../models/quote_vehicle.dart';
import '../models/vehicle_event_period.dart';

/// Resolves a logistics period for a [QuoteVehicle] link.
///
/// Priority:
/// 1. [QuoteVehicle.plannedDepartureAt] + [QuoteVehicle.plannedReturnAt]
///    when **both** are set and return is after departure;
/// 2. otherwise the quote event periods (same civil-date rules as
///    team/equipment), fatiados por [EventDaySpanBuilder];
/// 3. `null` / lista vazia when no valid period can be resolved — the link is
///    ignored.
///
/// Does **not** invent a missing planned timestamp when only one side is set.
abstract class VehicleEventPeriodResolver {
  static const fallbackStartHour = EventDaySpanBuilder.fallbackStartHour;
  static const fallbackStartMinute = EventDaySpanBuilder.fallbackStartMinute;
  static const fallbackEndHour = EventDaySpanBuilder.fallbackEndHour;
  static const fallbackEndMinute = EventDaySpanBuilder.fallbackEndMinute;

  /// Todos os períodos do vínculo, em ordem cronológica.
  static List<VehicleEventPeriod> resolveAll({
    required QuoteVehicle link,
    required Quote quote,
  }) {
    final planned = resolvePlanned(link);
    if (planned != null) {
      return List.unmodifiable([planned]);
    }
    return resolveAllFromEvent(quote.eventSnapshot);
  }

  /// Primeiro período do vínculo, ou `null` quando não há nenhum.
  static VehicleEventPeriod? resolve({
    required QuoteVehicle link,
    required Quote quote,
  }) {
    final periods = resolveAll(link: link, quote: quote);
    return periods.isEmpty ? null : periods.first;
  }

  /// Planned logistics window when both timestamps exist and are ordered.
  ///
  /// Sempre UM período, mesmo em evento por dia: os timestamps declarados
  /// descrevem o compromisso real do veículo (ida, permanência, volta), não uma
  /// janela de agenda — fatiá-los por dia inventaria uma informação que o
  /// operador não forneceu.
  static VehicleEventPeriod? resolvePlanned(QuoteVehicle link) {
    final departure = link.plannedDepartureAt;
    final returnAt = link.plannedReturnAt;
    if (departure == null || returnAt == null) {
      return null;
    }
    if (!returnAt.isAfter(departure)) {
      return null;
    }
    return VehicleEventPeriod(start: departure, end: returnAt);
  }

  /// Períodos derivados do evento — o caminho de fallback do vínculo.
  ///
  /// **Multi-dia contínuo:** um único período de `date + startTime` a
  /// `endCivilDate + endTime`, como antes da v36.
  ///
  /// **Por dia:** um período por dia, com os horários reais de cada dia — o
  /// veículo volta a ficar livre nos intervalos entre as janelas.
  ///
  /// Vazio quando o snapshot não tem data.
  static List<VehicleEventPeriod> resolveAllFromEvent(
    QuoteEventSnapshot snapshot,
  ) {
    return List.unmodifiable([
      for (final span in EventDaySpanBuilder.build(snapshot))
        VehicleEventPeriod(start: span.start, end: span.end),
    ]);
  }
}
