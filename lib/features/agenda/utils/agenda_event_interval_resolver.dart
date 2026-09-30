import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/utils/event_day_span_builder.dart';

class ResolvedAgendaInterval {
  const ResolvedAgendaInterval({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ResolvedAgendaInterval &&
            other.start == start &&
            other.end == end;
  }

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'ResolvedAgendaInterval($start -> $end)';
}

/// Converts a [QuoteEventSnapshot] (civil date + optional "HH:mm" strings)
/// into concrete local [DateTime] intervals, without any timezone conversion
/// (the civil date and local wall-clock time are preserved as-is).
///
/// O fatiamento em si mora em [EventDaySpanBuilder] — este resolvedor só troca
/// o vocabulário de volta para a Agenda. Ver o builder para as duas formas
/// temporais (contínuo x por dia) e para a regra de virada da meia-noite.
abstract class AgendaEventIntervalResolver {
  static const fallbackStartHour = EventDaySpanBuilder.fallbackStartHour;
  static const fallbackStartMinute = EventDaySpanBuilder.fallbackStartMinute;
  static const fallbackEndHour = EventDaySpanBuilder.fallbackEndHour;
  static const fallbackEndMinute = EventDaySpanBuilder.fallbackEndMinute;

  /// Todos os intervalos do evento, em ordem cronológica.
  ///
  /// Um evento de um dia rende **um** intervalo; um evento contínuo multi-dia
  /// rende **um** intervalo (um compromisso noturno não é dois); um evento por
  /// dia rende **um por dia**. Vazio quando o snapshot não tem data.
  static List<ResolvedAgendaInterval> resolveAll(
    QuoteEventSnapshot snapshot,
  ) {
    return List.unmodifiable([
      for (final span in EventDaySpanBuilder.build(snapshot))
        ResolvedAgendaInterval(start: span.start, end: span.end),
    ]);
  }

  /// Primeiro intervalo do evento, ou `null` quando não há data.
  ///
  /// Atalho para quem consulta um único dia e só precisa de um período de
  /// referência. Quem precisa cobrir a faixa inteira usa [resolveAll].
  static ResolvedAgendaInterval? resolve(QuoteEventSnapshot snapshot) {
    final intervals = resolveAll(snapshot);
    return intervals.isEmpty ? null : intervals.first;
  }
}
