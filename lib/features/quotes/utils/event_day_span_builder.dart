import '../models/event_day_times_mode.dart';
import '../models/quote_event_snapshot.dart';

/// Um intervalo concreto (data + hora local) em que o evento ocupa recursos.
class EventDaySpan {
  const EventDaySpan({required this.start, required this.end});

  /// Início, sempre uma data civil com o horário aplicado.
  final DateTime start;

  /// Término. Pode cair no dia seguinte (virada da meia-noite).
  final DateTime end;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is EventDaySpan && other.start == start && other.end == end;
  }

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'EventDaySpan($start -> $end)';
}

/// Traduz um [QuoteEventSnapshot] em **intervalos concretos** de ocupação.
///
/// Ponto único do fatiamento por dia. Existe porque Agenda, Equipamento,
/// Equipe, Veículo e (adiante) os PDFs precisam concordar sobre *como* um
/// evento vira tempo real — e a auditoria do CP-3 mostrou que os quatro
/// resolvedores eram quatro cópias quase idênticas da mesma regra. Manter o
/// fatiamento aqui, e não em cada consumidor, é o que impede que eles divirjam
/// sobre o mesmo evento — o mesmo princípio que levou `endCivilDate` para o
/// modelo.
///
/// Duas formas temporais, decididas por `dayTimesMode`:
///
/// * **contínuo** (`null`/`continuous`): UM intervalo, de
///   `date + startTime` a `endCivilDate + endTime`. É o comportamento de todo
///   registro anterior à v36 e do evento que atravessa a meia-noite —
///   `07/11 18:00 → 08/11 02:00` é UM compromisso noturno, não dois.
/// * **por dia** (`perDay`): um intervalo por dia abrangido, cada um com os
///   horários daquele dia — ou, na ausência de linha própria, com o par global
///   do evento. Com o par global e nenhuma linha, o resultado é "o mesmo
///   horário em todos os dias".
///
/// **Todo dia abrangido rende um intervalo.** Dia sem atividade (nenhum
/// horário naquele dia) está deliberadamente fora do escopo: vazio significa
/// "herda o global", não "não acontece nada".
abstract class EventDaySpanBuilder {
  static const fallbackStartHour = 0;
  static const fallbackStartMinute = 0;
  static const fallbackEndHour = 23;
  static const fallbackEndMinute = 59;

  /// Intervalos do evento, em ordem cronológica. Lista **vazia** quando o
  /// snapshot não tem data — um evento sem data não ocupa nada.
  static List<EventDaySpan> build(QuoteEventSnapshot snapshot) {
    if (snapshot.dayTimesMode == EventDayTimesMode.perDay) {
      return _buildPerDay(snapshot);
    }
    return _buildContinuous(snapshot);
  }

  /// Caminho do legado: um único intervalo, exatamente como antes da v36.
  static List<EventDaySpan> _buildContinuous(QuoteEventSnapshot snapshot) {
    final date = snapshot.date;
    if (date == null) {
      return const [];
    }

    final start = _applyTime(
      date,
      snapshot.startTime,
      fallbackHour: fallbackStartHour,
      fallbackMinute: fallbackStartMinute,
    );
    final end = _applyTime(
      snapshot.endCivilDate ?? date,
      snapshot.endTime,
      fallbackHour: fallbackEndHour,
      fallbackMinute: fallbackEndMinute,
    );

    return List.unmodifiable([
      EventDaySpan(start: start, end: _withOvernightWrap(start, end)),
    ]);
  }

  static List<EventDaySpan> _buildPerDay(QuoteEventSnapshot snapshot) {
    final spans = <EventDaySpan>[];
    for (final day in snapshot.coveredCivilDates()) {
      final dayTime = snapshot.dayTimeFor(day);
      final start = _applyTime(
        day,
        // Herança POR CAMPO: um dia pode trocar só o início e manter o término
        // global, ou vice-versa.
        dayTime?.startTime ?? snapshot.startTime,
        fallbackHour: fallbackStartHour,
        fallbackMinute: fallbackStartMinute,
      );
      final end = _applyTime(
        day,
        dayTime?.endTime ?? snapshot.endTime,
        fallbackHour: fallbackEndHour,
        fallbackMinute: fallbackEndMinute,
      );
      spans.add(
        EventDaySpan(start: start, end: _withOvernightWrap(start, end)),
      );
    }
    return List.unmodifiable(spans);
  }

  /// Término que não é posterior ao início pertence ao dia seguinte.
  ///
  /// Vale para os dois modos e é o que faz `22:00 → 02:00` virar uma noite.
  /// Um término IGUAL ao início também vira — o evento é tratado como uma
  /// janela de 24h, e nunca como um intervalo vazio, que não ocuparia nada.
  static DateTime _withOvernightWrap(DateTime start, DateTime end) {
    return end.isAfter(start) ? end : end.add(const Duration(days: 1));
  }

  /// Aplica o horário `HH:mm` sobre a data civil. `null` ou inválido cai no
  /// fallback — o mesmo tratamento de antes da v36.
  static DateTime _applyTime(
    DateTime civilDate,
    String? time, {
    required int fallbackHour,
    required int fallbackMinute,
  }) {
    final parsed = parseTime(time);
    return DateTime(
      civilDate.year,
      civilDate.month,
      civilDate.day,
      parsed?.hour ?? fallbackHour,
      parsed?.minute ?? fallbackMinute,
    );
  }

  /// Interpreta `HH:mm`. Devolve `null` para ausente, malformado ou fora de
  /// faixa — nunca lança.
  static ({int hour, int minute})? parseTime(String? value) {
    if (value == null) {
      return null;
    }
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) {
      return null;
    }

    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return null;
    }

    return (hour: hour, minute: minute);
  }
}
