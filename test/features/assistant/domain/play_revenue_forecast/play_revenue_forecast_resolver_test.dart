import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/domain/play_revenue_forecast/play_revenue_forecast.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const resolver = PlayRevenueForecastResolver();

  final november = PlayDateResolution.window(
    from: DateTime(2026, 11, 1),
    to: DateTime(2026, 11, 30),
    label: 'novembro',
  );

  group('CP-6 PlayRevenueForecastResolver — o que é faturamento previsto', () {
    test('1. "quanto vou faturar no mês que vem" é reconhecido com o período',
        () {
      final request = resolver.resolve(
        'quanto vou faturar com os eventos do mês que vem?',
        dateResolution: november,
      );

      expect(request, isNotNull);
      expect(request!.hasPeriod, isTrue);
      expect(request.periodFrom, DateTime(2026, 11, 1));
      expect(request.periodTo, DateTime(2026, 11, 30));
    });

    test('2. "faturamento previsto" e "previsão de receita" também', () {
      for (final phrase in [
        'qual o faturamento previsto para novembro?',
        'me mostra a previsão de faturamento de novembro',
        'previsão de receita em novembro',
        'receita prevista de novembro',
      ]) {
        expect(
          resolver.resolve(phrase, dateResolution: november),
          isNotNull,
          reason: phrase,
        );
      }
    });

    test('3. sem período a pergunta é reconhecida, mas sem período', () {
      final request = resolver.resolve('quanto vou faturar?');

      expect(request, isNotNull);
      expect(request!.hasPeriod, isFalse);
      expect(request.periodFrom, isNull);
      expect(request.periodTo, isNull);
    });

    test('4. um dia só vale como período de um dia', () {
      final day = PlayDateResolution.single(DateTime(2026, 12, 12));
      final request = resolver.resolve(
        'quanto vou faturar no show do dia 12?',
        dateResolution: day,
      );

      expect(request, isNotNull);
      expect(request!.periodFrom, DateTime(2026, 12, 12));
      expect(request.periodTo, DateTime(2026, 12, 12));
    });
  });

  group('CP-6 PlayRevenueForecastResolver — o que NÃO é faturamento previsto',
      () {
    test('5. faturamento emitido e nota fiscal não são previsão', () {
      for (final phrase in [
        'emitiu a nota fiscal?',
        'quantas NF eu tenho em novembro?',
        'quanto faturei em novembro?',
        'quanto já foi faturado em novembro?',
        'como está o faturamento do mês?',
        'tem alguma NFSe pendente?',
      ]) {
        expect(
          resolver.resolve(phrase, dateResolution: november),
          isNull,
          reason: phrase,
        );
      }
    });

    test('6. financeiro continua fora do escopo', () {
      for (final phrase in [
        'quanto tenho a receber no mês que vem?',
        'como está o fluxo de caixa de novembro?',
        'quais contas a pagar eu tenho?',
        'como está meu financeiro?',
      ]) {
        expect(
          resolver.resolve(phrase, dateResolution: november),
          isNull,
          reason: phrase,
        );
      }
    });

    test('7. "faturar" no passado ou sem futuro não é previsão', () {
      expect(
        resolver.resolve('preciso faturar os eventos', dateResolution: november),
        isNull,
      );
      expect(resolver.resolve('vamos faturar isso depois'), isNull);
    });

    test('8. texto vazio nunca é previsão', () {
      expect(resolver.resolve('   '), isNull);
      expect(resolver.resolve('', dateResolution: november), isNull);
    });
  });
}
