/// Horário próprio de UM dia específico na fotografia congelada do evento
/// (v36) — o espelho de `QuoteEventDayTime` no domínio do contrato.
///
/// A duplicação é deliberada e segue o mesmo critério dos demais campos dos
/// dois snapshots: o contrato é imutável depois de criado e não deve depender
/// do modelo vivo do orçamento para se descrever. Os dois tipos descrevem o
/// mesmo dado justamente para que a fotografia possa divergir do orçamento sem
/// arrastar o orçamento junto.
///
/// **Regra de resolução (por campo):** cada campo `null` cai para o valor
/// global correspondente (`startTime`/`endTime` do snapshot). Uma linha com os
/// dois campos `null` equivale a não existir. É a mesma regra do orçamento —
/// contrato e orçamento nunca podem discordar sobre o horário de um dia.
class ContractEventDayTime {
  const ContractEventDayTime({
    required this.date,
    this.startTime,
    this.endTime,
  });

  /// Dia civil coberto (ano/mês/dia). O horário do dia vem de
  /// [startTime]/[endTime], nunca daqui.
  final DateTime date;

  /// Horário de início no formato `HH:mm`. `null` = herda o início global.
  final String? startTime;

  /// Horário de término no formato `HH:mm`. `null` = herda o término global.
  /// Término anterior ao início no mesmo dia representa a virada da noite.
  final String? endTime;

  ContractEventDayTime copyWith({
    DateTime? date,
    String? startTime,
    String? endTime,
    bool clearStartTime = false,
    bool clearEndTime = false,
  }) {
    return ContractEventDayTime(
      date: date ?? this.date,
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ContractEventDayTime &&
            other.date == date &&
            other.startTime == startTime &&
            other.endTime == endTime;
  }

  @override
  int get hashCode => Object.hash(date, startTime, endTime);

  @override
  String toString() =>
      'ContractEventDayTime(date: $date, startTime: $startTime, '
      'endTime: $endTime)';
}
