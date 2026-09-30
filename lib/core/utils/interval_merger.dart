/// Funde intervalos que se sobrepõem ou se tocam.
///
/// Existe por causa do evento POR DIA (v36): um único orçamento passa a render
/// vários intervalos, e os calculadores de disponibilidade precisam tratá-los
/// como **uma** demanda. Dois motivos concretos:
///
/// 1. **Pico de concorrência.** Se as janelas de um mesmo orçamento se
///    sobrepõem (dia 7 vira a noite até 02:00 e o dia 8 começa 01:00), varrer
///    as duas somaria a mesma quantidade duas vezes e o pico sairia inflado —
///    como se o recurso fosse usado em dobro no horário comum.
/// 2. **Auto-conflito.** Sem fundir, a segunda janela de um orçamento seria
///    "outra demanda" para efeito de sobreposição, e o orçamento conflitaria
///    consigo mesmo.
///
/// Intervalos que apenas se TOCAM (`16:00` fim e `16:00` início) também são
/// fundidos: para a mesma demanda, a quantidade reservada é a mesma e a
/// distinção não muda nenhum resultado.
///
/// Trabalha sobre registros para não depender de nenhum tipo de feature — os
/// calculadores convertem de e para os seus próprios modelos.
abstract class IntervalMerger {
  /// Versão ordenada e fundida de [intervals]. Devolve lista imutável.
  static List<({DateTime start, DateTime end})> merge(
    List<({DateTime start, DateTime end})> intervals,
  ) {
    if (intervals.isEmpty) {
      return const [];
    }
    if (intervals.length == 1) {
      return List.unmodifiable(intervals);
    }

    final sorted = [...intervals]
      ..sort((a, b) {
        final byStart = a.start.compareTo(b.start);
        return byStart != 0 ? byStart : a.end.compareTo(b.end);
      });

    final merged = <({DateTime start, DateTime end})>[];
    var current = sorted.first;
    for (final next in sorted.skip(1)) {
      if (next.start.isAfter(current.end)) {
        merged.add(current);
        current = next;
        continue;
      }
      // Sobreposto ou encostado: estende o fim quando o próximo vai além.
      if (next.end.isAfter(current.end)) {
        current = (start: current.start, end: next.end);
      }
    }
    merged.add(current);

    return List.unmodifiable(merged);
  }
}
