/// Aritmética CIVIL de faixa de dias — anos/meses/dias, nunca horas.
///
/// Ponto único da regra que responde a duas perguntas sobre qualquer evento
/// multi-dia: *em que dia ele termina* e *quais dias ele abrange*. Mora aqui, e
/// não em cada consumidor, porque o modelo do orçamento, o do contrato, o
/// fatiamento de disponibilidade e a apresentação precisam concordar — se duas
/// dessas cópias divergirem, o mesmo evento passa a ocupar dias diferentes
/// conforme a tela que o lê.
///
/// Nenhuma das funções olha para horas: `07/11 15:00` e `07/11 03:00` são o
/// mesmo dia civil. Somar 24h em vez de incrementar o dia erraria no horário de
/// verão; por isso a enumeração constrói cada data com o construtor, que
/// normaliza o overflow de mês e ano sozinho.
abstract class CivilDayRange {
  /// Teto de dias que [between] enumera.
  ///
  /// Existe para que uma data final corrompida — um ano digitado errado, um
  /// dado importado torto — não transforme a enumeração num laço praticamente
  /// infinito. O corte é a partir do início: se a faixa for absurda, os
  /// primeiros dias continuam corretos em vez de a leitura travar.
  static const maxDays = 366;

  /// Data civil em que a faixa **termina**.
  ///
  /// Sem término, termina no próprio início. Um término ANTERIOR ao início é
  /// ignorado em favor do início, para que uma faixa invertida não produza uma
  /// enumeração vazia nem um término no passado.
  static DateTime? endCivilDate({DateTime? start, DateTime? end}) {
    if (start == null) {
      return null;
    }
    final startDay = DateTime(start.year, start.month, start.day);
    if (end == null) {
      return startDay;
    }
    final endDay = DateTime(end.year, end.month, end.day);
    return endDay.isBefore(startDay) ? startDay : endDay;
  }

  /// Dias civis de `start` a [endCivilDate], inclusive.
  ///
  /// Lista vazia quando não há início. Um único dia devolve exatamente o seu
  /// dia; `07/11` a `09/11` devolve três entradas.
  static List<DateTime> between({
    DateTime? start,
    DateTime? end,
    int maxDays = maxDays,
  }) {
    final last = endCivilDate(start: start, end: end);
    if (start == null || last == null) {
      return const [];
    }

    final days = <DateTime>[];
    var current = DateTime(start.year, start.month, start.day);
    while (!current.isAfter(last) && days.length < maxDays) {
      days.add(current);
      current = DateTime(current.year, current.month, current.day + 1);
    }
    return List.unmodifiable(days);
  }
}
