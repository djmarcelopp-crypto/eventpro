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
    );
  }
}
