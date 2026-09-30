import 'event_day_times_mode.dart';
import 'quote_event_day_time.dart';

class QuoteEventSnapshot {
  const QuoteEventSnapshot({
    this.name,
    this.type,
    this.date,
    this.endDate,
    this.startTime,
    this.endTime,
    this.venueName,
    this.addressSummary,
    this.guestCount,
    this.honoreeName,
    this.dayTimesMode,
    this.dayTimes = const [],
  });

  final String? name;
  final String? type;
  final DateTime? date;

  /// Data final do evento (v34). `null` significa evento de um único dia —
  /// exatamente o comportamento de todo orçamento anterior à v34. Só deve ser
  /// preenchida quando o evento termina em dia diferente de [date]; quando
  /// igual, a exibição e o PDF continuam mostrando uma única data.
  final DateTime? endDate;

  final String? startTime;
  final String? endTime;
  final String? venueName;
  final String? addressSummary;
  final int? guestCount;

  /// Nome do homenageado do evento (aniversariante, debutante, formando…).
  ///
  /// Campo deliberadamente genérico: a seção continua sendo "Dados do Evento"
  /// e não fecha a porta para outros tipos de homenagem no futuro.
  final String? honoreeName;

  /// Forma temporal do evento ao longo dos dias que ele abrange (v36).
  ///
  /// `null` = [EventDayTimesMode.continuous]: um único intervalo contínuo de
  /// [startTime] a [endTime], de ponta a ponta da faixa. É o estado de todo
  /// orçamento anterior à v36 e continua sendo o comportamento padrão.
  final EventDayTimesMode? dayTimesMode;

  /// Horários próprios de dias específicos (v36). Vazio por padrão.
  ///
  /// Só é consultada quando [dayTimesMode] é [EventDayTimesMode.perDay]. Um dia
  /// ausente desta coleção usa [startTime]/[endTime] como padrão — por isso
  /// "o mesmo horário em todos os dias" não precisa de nenhuma linha. Ver
  /// [QuoteEventDayTime] para a regra de resolução campo a campo.
  final List<QuoteEventDayTime> dayTimes;

  /// `true` quando o evento tem horários definidos dia a dia.
  bool get usesPerDayTimes => dayTimesMode == EventDayTimesMode.perDay;

  /// Teto de dias que [coveredCivilDates] enumera.
  ///
  /// Existe para que um `endDate` corrompido — um ano digitado errado, um dado
  /// importado torto — não transforme a enumeração num laço praticamente
  /// infinito. É o mesmo tipo de defesa que o construtor do calendário já faz
  /// ao indexar as ocupações.
  static const maxCoveredCivilDates = 366;

  /// Dias civis abrangidos pelo evento, de `date` a [endCivilDate], inclusive.
  ///
  /// Lista vazia quando não há data. Um evento de um dia devolve exatamente o
  /// seu dia; um evento de 07 a 09/11 devolve três entradas. Limitada a
  /// [maxCoveredCivilDates] entradas, sempre a partir do início — se a faixa for
  /// absurda, os primeiros dias continuam corretos em vez de a leitura travar.
  List<DateTime> coveredCivilDates({int maxDays = maxCoveredCivilDates}) {
    final start = date;
    final last = endCivilDate;
    if (start == null || last == null) {
      return const [];
    }

    final days = <DateTime>[];
    var current = DateTime(start.year, start.month, start.day);
    while (!current.isAfter(last) && days.length < maxDays) {
      days.add(current);
      // Incrementar o DIA (não somar 24h) mantém a aritmética civil: o
      // construtor normaliza o overflow de mês e ano, e nenhum horário de
      // verão entra na conta.
      current = DateTime(current.year, current.month, current.day + 1);
    }
    return List.unmodifiable(days);
  }

  /// Horário próprio de [day], ou `null` quando o dia não tem linha.
  ///
  /// A comparação é CIVIL (ano/mês/dia), não por igualdade de `DateTime`: a
  /// data vinda do banco e a data derivada da faixa podem carregar horas ou
  /// `isUtc` diferentes e ainda assim serem o mesmo dia.
  QuoteEventDayTime? dayTimeFor(DateTime day) {
    for (final dayTime in dayTimes) {
      if (dayTime.date.year == day.year &&
          dayTime.date.month == day.month &&
          dayTime.date.day == day.day) {
        return dayTime;
      }
    }
    return null;
  }

  static const empty = QuoteEventSnapshot();

  /// `true` quando o evento ocupa mais de um dia — única condição em que a
  /// faixa "data inicial a data final" é exibida. Datas iguais ou ausentes
  /// preservam o comportamento de data única.
  bool get isMultiDay {
    final start = date;
    final end = endDate;
    if (start == null || end == null) {
      return false;
    }
    return start.year != end.year ||
        start.month != end.month ||
        start.day != end.day;
  }

  /// Data civil em que o evento **termina** — o único ponto que decide qual dia
  /// recebe o horário de término.
  ///
  /// Ponto único da regra multi-dia, deliberadamente no modelo e não em cada
  /// consumidor: os quatro resolvedores de período (Agenda, Equipamento,
  /// Equipe, Veículo) compartilham exatamente esta decisão, e duplicá-la quatro
  /// vezes abriria a porta para eles divergirem sobre o mesmo evento.
  ///
  /// Regras:
  /// * `endDate` nulo -> devolve [date]. É o estado de todo orçamento anterior
  ///   à v34 e de todo evento de um dia, então o resultado é idêntico ao de
  ///   antes da v34;
  /// * `endDate` igual a [date] -> devolve [date] (o formulário já normaliza
  ///   esse caso para nulo, mas o modelo não depende disso);
  /// * `endDate` anterior a [date] -> devolve [date]. Dado invertido é
  ///   inválido e a UI o recusa, mas um motor de disponibilidade não pode
  ///   derivar um período sem sentido de um registro inconsistente: o
  ///   conservador é tratá-lo como evento de um dia;
  /// * caso contrário -> devolve a data final, normalizada para meia-noite
  ///   civil (a hora vem do `endTime`, não daqui);
  /// * [date] nulo -> `null`, pois sem data inicial não há evento.
  DateTime? get endCivilDate {
    final start = date;
    if (start == null) {
      return null;
    }
    final end = endDate;
    if (end == null) {
      return DateTime(start.year, start.month, start.day);
    }

    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    return endDay.isBefore(startDay) ? startDay : endDay;
  }

  QuoteEventSnapshot copyWith({
    String? name,
    String? type,
    DateTime? date,
    DateTime? endDate,
    String? startTime,
    String? endTime,
    String? venueName,
    String? addressSummary,
    int? guestCount,
    String? honoreeName,
    EventDayTimesMode? dayTimesMode,
    List<QuoteEventDayTime>? dayTimes,
    bool clearName = false,
    bool clearType = false,
    bool clearDate = false,
    bool clearEndDate = false,
    bool clearStartTime = false,
    bool clearEndTime = false,
    bool clearVenueName = false,
    bool clearAddressSummary = false,
    bool clearGuestCount = false,
    bool clearHonoreeName = false,
    bool clearDayTimesMode = false,
    bool clearDayTimes = false,
  }) {
    return QuoteEventSnapshot(
      name: clearName ? null : (name ?? this.name),
      type: clearType ? null : (type ?? this.type),
      date: clearDate ? null : (date ?? this.date),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
      venueName: clearVenueName ? null : (venueName ?? this.venueName),
      addressSummary: clearAddressSummary
          ? null
          : (addressSummary ?? this.addressSummary),
      guestCount: clearGuestCount ? null : (guestCount ?? this.guestCount),
      honoreeName: clearHonoreeName
          ? null
          : (honoreeName ?? this.honoreeName),
      dayTimesMode: clearDayTimesMode
          ? null
          : (dayTimesMode ?? this.dayTimesMode),
      dayTimes: clearDayTimes ? const [] : (dayTimes ?? this.dayTimes),
    );
  }
}
