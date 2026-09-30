/// Horário próprio de UM dia específico de um evento multi-dia (v36).
///
/// Só faz sentido quando o evento está em `EventDayTimesMode.perDay`. Cada
/// linha descreve os horários de um único dia civil; dias sem linha usam o par
/// `startTime`/`endTime` global do evento como padrão.
///
/// **Regra de resolução (por campo):** cada campo `null` cai para o valor
/// global correspondente, de forma independente. Uma linha só com `startTime`
/// troca apenas o início daquele dia e mantém o término global — e uma linha
/// com os dois campos `null` equivale a não existir (o formulário não a cria).
/// É essa regra que faz "aplicar o mesmo horário a todos os dias" custar ZERO
/// linhas: com o par global preenchido e a coleção vazia, todos os dias já
/// estão definidos.
///
/// Dia sem atividade (nenhum horário naquele dia específico) está **fora do
/// escopo** da v36: todo dia abrangido pelo intervalo tem horário, próprio ou
/// herdado.
class QuoteEventDayTime {
  const QuoteEventDayTime({required this.date, this.startTime, this.endTime});

  /// Dia civil coberto. Só ano/mês/dia importam — o horário do dia nunca vem
  /// daqui, e sim de [startTime]/[endTime].
  final DateTime date;

  /// Horário de início no formato `HH:mm` (mesma convenção de
  /// `QuoteTimeFormatter`). `null` = herda o início global do evento.
  final String? startTime;

  /// Horário de término no formato `HH:mm`. `null` = herda o término global do
  /// evento. Um término anterior ao início no mesmo dia representa a virada da
  /// noite, exatamente como no modo contínuo.
  final String? endTime;

  QuoteEventDayTime copyWith({
    DateTime? date,
    String? startTime,
    String? endTime,
    bool clearStartTime = false,
    bool clearEndTime = false,
  }) {
    return QuoteEventDayTime(
      date: date ?? this.date,
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is QuoteEventDayTime &&
            other.date == date &&
            other.startTime == startTime &&
            other.endTime == endTime;
  }

  @override
  int get hashCode => Object.hash(date, startTime, endTime);

  @override
  String toString() =>
      'QuoteEventDayTime(date: $date, startTime: $startTime, '
      'endTime: $endTime)';
}
