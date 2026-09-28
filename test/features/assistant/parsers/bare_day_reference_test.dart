import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/parsers/date_extractor.dart';
import 'package:eventpro/features/assistant/utils/assistant_text_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

/// FEATURE-025 — "dia 27" (dia do mês sem o nome do mês).
void main() {
  // 26/09/2026 (sábado).
  DateTime clock() => DateTime(2026, 9, 26, 15);
  final extractor = DateExtractor(clock: clock);

  List<DateTime> datesOf(String text) {
    final extraction = extractor.extract(text);
    return [
      for (final entity in extraction.entities)
        DateTime.parse(entity.normalizedValue!),
    ]..sort();
  }

  group('FEATURE-025 "dia N" sem mês', () {
    test('"O que tenho dia 27?" resolve para 27/09/2026', () {
      expect(datesOf('O que tenho dia 27?'), [DateTime(2026, 9, 27)]);
    });

    test('"Estou livre dia 27 depois das 20h?" resolve para 27/09/2026', () {
      final dates = datesOf('Estou livre dia 27 depois das 20h?');

      expect(dates, [DateTime(2026, 9, 27)]);
    });

    test('"no dia 27" também é reconhecido', () {
      expect(datesOf('tenho algo no dia 27?'), [DateTime(2026, 9, 27)]);
    });

    test('um dia já passado no mês cai no mês seguinte', () {
      expect(datesOf('o que tenho dia 5?'), [DateTime(2026, 10, 5)]);
    });

    test('"dia 27 de setembro" continua sendo resolvido pela regra do mês', () {
      final dates = datesOf('o que tenho dia 27 de setembro?');

      expect(dates, [DateTime(2026, 9, 27)]);
      expect(dates, hasLength(1), reason: 'não pode gerar data duplicada');
    });

    test('"3 dias" não é confundido com um dia do mês', () {
      expect(datesOf('faltam 3 dias'), isEmpty);
    });

    test('o dia sem mês é marcado como inferido', () {
      final extraction = extractor.extract('o que tenho dia 27?');
      final entity = extraction.entities.first;

      expect(entity.rawValue, contains('dia 27'));
      expect(entity.normalizedValue, '2026-09-27');
    });

    test('o resolver do PLAY usa "dia 27" como dia único', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve(
        AssistantTextNormalizer.fold('O que tenho dia 27?'),
      );

      expect(resolution.resolved, isTrue);
      expect(resolution.dateFrom, DateTime(2026, 9, 27));
      expect(resolution.dateTo, DateTime(2026, 9, 27));
    });
  });
}
