import '../../quotes/models/quote_event_snapshot.dart';
import '../../quotes/utils/event_day_span_builder.dart';
import '../models/team_event_period.dart';

/// Resolves a quote event snapshot into concrete local periods for team
/// schedule overlap checks.
///
/// Rules match civil-date conversion (optional `HH:mm`, overnight wrap) but
/// this class does **not** depend on the Agenda feature.
///
/// O fatiamento mora em [EventDaySpanBuilder]; aqui só há a tradução para o
/// vocabulário da Equipe.
abstract class TeamEventPeriodResolver {
  static const fallbackStartHour = EventDaySpanBuilder.fallbackStartHour;
  static const fallbackStartMinute = EventDaySpanBuilder.fallbackStartMinute;
  static const fallbackEndHour = EventDaySpanBuilder.fallbackEndHour;
  static const fallbackEndMinute = EventDaySpanBuilder.fallbackEndMinute;

  /// Todos os períodos do evento, em ordem cronológica.
  ///
  /// **Multi-dia contínuo:** um único período de `date + startTime` a
  /// `endCivilDate + endTime`, como antes da v36 — quem estiver escalado em
  /// qualquer dia da faixa conflita.
  ///
  /// **Por dia:** um período por dia. A equipe é comprometida nas janelas
  /// reais de cada dia, e o intervalo livre entre elas volta a aceitar escalas.
  ///
  /// Vazio quando o snapshot não tem data.
  static List<TeamEventPeriod> resolveAll(QuoteEventSnapshot snapshot) {
    return List.unmodifiable([
      for (final span in EventDaySpanBuilder.build(snapshot))
        TeamEventPeriod(start: span.start, end: span.end),
    ]);
  }

  /// Primeiro período do evento, ou `null` quando não há data.
  static TeamEventPeriod? resolve(QuoteEventSnapshot snapshot) {
    final periods = resolveAll(snapshot);
    return periods.isEmpty ? null : periods.first;
  }
}
