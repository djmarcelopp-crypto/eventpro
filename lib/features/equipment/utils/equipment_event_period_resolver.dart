import '../../quotes/models/quote_event_snapshot.dart';
import '../../quotes/utils/event_day_span_builder.dart';
import '../models/equipment_event_period.dart';

/// Resolves a quote event snapshot into concrete local periods for stock
/// overlap checks.
///
/// Rules match civil-date agenda conversion (optional `HH:mm`, overnight wrap)
/// but this class does **not** depend on the Agenda feature.
///
/// O fatiamento mora em [EventDaySpanBuilder]; aqui só há a tradução para o
/// vocabulário do Equipamento.
abstract class EquipmentEventPeriodResolver {
  static const fallbackStartHour = EventDaySpanBuilder.fallbackStartHour;
  static const fallbackStartMinute = EventDaySpanBuilder.fallbackStartMinute;
  static const fallbackEndHour = EventDaySpanBuilder.fallbackEndHour;
  static const fallbackEndMinute = EventDaySpanBuilder.fallbackEndMinute;

  /// Todos os períodos do evento, em ordem cronológica.
  ///
  /// **Multi-dia contínuo:** um único período de `date + startTime` a
  /// `endCivilDate + endTime`, como antes da v36 — o estoque fica retido em
  /// **todos** os dias da faixa.
  ///
  /// **Por dia:** um período por dia, com os horários daquele dia. O estoque é
  /// retido em cada janela real, e não de ponta a ponta.
  ///
  /// Vazio quando o snapshot não tem data — o orçamento não consome estoque.
  static List<EquipmentEventPeriod> resolveAll(QuoteEventSnapshot snapshot) {
    return List.unmodifiable([
      for (final span in EventDaySpanBuilder.build(snapshot))
        EquipmentEventPeriod(start: span.start, end: span.end),
    ]);
  }

  /// Primeiro período do evento, ou `null` quando não há data.
  static EquipmentEventPeriod? resolve(QuoteEventSnapshot snapshot) {
    final periods = resolveAll(snapshot);
    return periods.isEmpty ? null : periods.first;
  }
}
