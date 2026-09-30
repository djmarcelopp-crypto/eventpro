// CP-3 (v36) — fusão de intervalos.
//
// Existe para o evento POR DIA: um único orçamento passa a render vários
// intervalos, e os calculadores de disponibilidade precisam tratá-los como UMA
// demanda. Sem fundir, janelas sobrepostas do mesmo orçamento somariam a
// quantidade duas vezes no pico de concorrência e o orçamento conflitaria
// consigo mesmo.
import 'package:eventpro/core/utils/interval_merger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ({DateTime start, DateTime end}) interval(
    int day,
    int startHour,
    int endHour,
  ) {
    return (
      start: DateTime(2026, 11, day, startHour),
      end: DateTime(2026, 11, day, endHour),
    );
  }

  group('IntervalMerger.merge', () {
    test('lista vazia continua vazia', () {
      expect(IntervalMerger.merge(const []), isEmpty);
    });

    test('um único intervalo é devolvido como está', () {
      final single = interval(7, 9, 18);

      expect(IntervalMerger.merge([single]), equals([single]));
    });

    test('intervalos disjuntos são preservados e ordenados', () {
      final merged = IntervalMerger.merge([
        interval(8, 9, 18),
        interval(7, 9, 18),
      ]);

      expect(merged, hasLength(2));
      expect(merged[0].start, DateTime(2026, 11, 7, 9));
      expect(merged[1].start, DateTime(2026, 11, 8, 9));
    });

    test('intervalos sobrepostos viram um só, com o fim mais tardio', () {
      final merged = IntervalMerger.merge([
        (
          start: DateTime(2026, 11, 7, 20),
          end: DateTime(2026, 11, 8, 2),
        ),
        (
          start: DateTime(2026, 11, 8, 1),
          end: DateTime(2026, 11, 8, 6),
        ),
      ]);

      expect(
        merged,
        hasLength(1),
        reason:
            'é a virada de noite que invade a janela do dia seguinte: o '
            'recurso é o MESMO, então a demanda é uma só',
      );
      expect(merged.single.start, DateTime(2026, 11, 7, 20));
      expect(merged.single.end, DateTime(2026, 11, 8, 6));
    });

    test('intervalos que apenas se TOCAM também são fundidos', () {
      final merged = IntervalMerger.merge([
        interval(7, 9, 16),
        interval(7, 16, 18),
      ]);

      expect(merged, hasLength(1));
      expect(merged.single.start, DateTime(2026, 11, 7, 9));
      expect(merged.single.end, DateTime(2026, 11, 7, 18));
    });

    test('intervalo contido em outro não estende o fim', () {
      final merged = IntervalMerger.merge([
        interval(7, 9, 18),
        interval(7, 10, 12),
      ]);

      expect(merged, hasLength(1));
      expect(merged.single.end, DateTime(2026, 11, 7, 18));
    });

    test('cadeia de sobreposições colapsa num único intervalo', () {
      final merged = IntervalMerger.merge([
        interval(7, 9, 11),
        interval(7, 10, 13),
        interval(7, 12, 15),
        interval(7, 14, 17),
      ]);

      expect(merged, hasLength(1));
      expect(merged.single.start, DateTime(2026, 11, 7, 9));
      expect(merged.single.end, DateTime(2026, 11, 7, 17));
    });

    test('a entrada original não é mutada', () {
      final first = interval(8, 9, 18);
      final second = interval(7, 9, 18);
      final input = [first, second];

      IntervalMerger.merge(input);

      expect(input[0], equals(first));
      expect(input[1], equals(second));
    });

    test('o resultado é imutável', () {
      final merged = IntervalMerger.merge([interval(7, 9, 18)]);

      expect(
        () => merged.add(interval(8, 9, 18)),
        throwsUnsupportedError,
      );
    });
  });
}
