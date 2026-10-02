import 'package:eventpro/features/assistant/domain/play_revenue_forecast/play_revenue_forecast.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _nov(int day) => DateTime(2026, 11, day);

PlayRevenueForecastContract _contract({
  required int day,
  required int totalCents,
  String? publicNumber,
}) {
  return PlayRevenueForecastContract(
    eventDate: _nov(day),
    totalCents: totalCents,
    publicNumber: publicNumber,
  );
}

PlayRevenueForecastProjection _projection({
  List<PlayRevenueForecastContract>? contracts,
  int unpriced = 0,
  int undated = 0,
  bool scanCapped = false,
}) {
  return PlayRevenueForecastProjection(
    periodFrom: DateTime(2026, 11, 1),
    periodTo: DateTime(2026, 11, 30),
    contracts:
        contracts ??
        [_contract(day: 5, totalCents: 500000, publicNumber: 'CTR-2026-0001')],
    unpricedInPeriodCount: unpriced,
    undatedContractCount: undated,
    scanCapped: scanCapped,
  );
}

void main() {
  group('CP-6 PlayRevenueForecastPhraser', () {
    test('1. encontrado soma os contratos assinados e cita o período', () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastFound(
          _projection(
            contracts: [
              _contract(day: 5, totalCents: 500000, publicNumber: 'CTR-2026-0001'),
              _contract(day: 20, totalCents: 250000, publicNumber: 'CTR-2026-0002'),
            ],
          ),
        ),
      );

      expect(text, contains('Faturamento previsto'));
      expect(text, contains('de 01/11/2026 a 30/11/2026'));
      expect(text, contains('R\$ 7.500,00'));
      expect(text, contains('2 contratos assinados'));
      expect(text, contains('CTR-2026-0001'));
      expect(text, contains('CTR-2026-0002'));
      expect(text.toLowerCase(), isNot(contains('orçamento')));
      expect(text.toLowerCase(), isNot(contains('nota fiscal')));
    });

    test('2. mais de três contratos são resumidos', () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastFound(
          _projection(
            contracts: [
              for (var i = 1; i <= 5; i++)
                _contract(day: i, totalCents: 100000, publicNumber: 'CTR-2026-000$i'),
            ],
          ),
        ),
      );

      expect(text, contains('e mais 2'));
    });

    test('3. vazio é um zero real, não um erro', () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastEmpty(
          periodFrom: DateTime(2026, 11, 1),
          periodTo: DateTime(2026, 11, 30),
        ),
      );

      expect(text, contains('R\$ 0,00'));
      expect(text.toLowerCase(), contains('nenhum contrato assinado'));
    });

    test('4. sem período o assistente pergunta — nunca inventa a janela', () {
      final text = PlayRevenueForecastPhraser.phrase(
        const PlayRevenueForecastMissingPeriod(),
      );

      expect(text.toLowerCase(), contains('me diz o período'));
      expect(text, isNot(contains('R\$')));
    });

    test('5. falha de leitura é admitida, nunca vira R\$ 0,00', () {
      final text = PlayRevenueForecastPhraser.phrase(
        const PlayRevenueForecastInternalFallback(),
      );

      expect(text, isNot(contains('R\$ 0,00')));
      expect(text.toLowerCase(), contains('não consegui consultar'));
    });

    test('6. total parcial é rotulado como parcial', () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastFound(_projection(unpriced: 2, scanCapped: true)),
      );

      expect(text, contains('Ficaram fora da soma 2 contratos'));
      expect(text, contains('piso'));
    });

    test('6b. contrato sem data de evento tem ressalva própria', () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastFound(_projection(undated: 1)),
      );

      expect(text, contains('sem data de evento'));
      // Não pode ser confundido com o contrato do período sem valor.
      expect(text, isNot(contains('do período sem valor localizado')));
    });

    test('6c. total não fechado nomeia o que travou, sem convidar a retentar',
        () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastIncomplete(
          periodFrom: DateTime(2026, 11, 1),
          periodTo: DateTime(2026, 11, 30),
          unpricedInPeriodCount: 1,
          undatedContractCount: 2,
        ),
      );

      expect(text, isNot(contains('R\$ 0,00')));
      expect(text, contains('1 contrato assinado com evento no período'));
      expect(text, contains('2 contratos assinados sem data de evento'));
      // Um total não fechado não é falha de leitura: não se pede retry.
      expect(text.toLowerCase(), isNot(contains('tenta de novo')));
    });

    test('7. contrato sem número canônico não some da soma', () {
      final text = PlayRevenueForecastPhraser.phrase(
        PlayRevenueForecastFound(
          _projection(contracts: [_contract(day: 9, totalCents: 123456)]),
        ),
      );

      expect(text, contains('R\$ 1.234,56'));
      expect(text, contains('1 contrato assinado'));
      expect(text, isNot(contains('Contratos:')));
    });

    test('8. formatBrl formata centavos determinísticamente', () {
      expect(PlayRevenueForecastPhraser.formatBrl(0), 'R\$ 0,00');
      expect(PlayRevenueForecastPhraser.formatBrl(5), 'R\$ 0,05');
      expect(PlayRevenueForecastPhraser.formatBrl(123456789), 'R\$ 1.234.567,89');
    });
  });
}
