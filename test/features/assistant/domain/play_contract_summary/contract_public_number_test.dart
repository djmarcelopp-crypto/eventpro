import 'package:eventpro/features/assistant/domain/play_contract_summary/play_contract_summary.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-4 — gramática do número público de contrato (`CTR-AAAA-NNNN`).
///
/// Precisa espelhar exatamente o que `ContractService._nextContractNumber`
/// produz, e nunca aceitar um `ORC-` por engano.
void main() {
  group('CP-4 contract public number', () {
    test('extrai o número canônico em maiúsculas', () {
      expect(
        extractContractPublicNumber('abre o ctr-2026-0001 pra mim'),
        'CTR-2026-0001',
      );
    });

    test('aceita exatamente o canônico, com espaços em volta', () {
      expect(isCanonicalContractPublicNumber('CTR-2026-0001'), isTrue);
      expect(isCanonicalContractPublicNumber('  ctr-2026-0001  '), isTrue);
    });

    test('rejeita formatos parciais, colados ou de outro módulo', () {
      for (final raw in const [
        'CTR-26-1',
        'CTR-2026-1',
        'CTR-2026-00012',
        'CTR-2026-0001ABC',
        'XCTR-2026-0001',
        'ORC-2026-0001',
        'contrato',
        '',
      ]) {
        expect(
          isCanonicalContractPublicNumber(raw),
          isFalse,
          reason: 'aceitou indevidamente: "$raw"',
        );
      }
    });

    test('coleta todos os canônicos, sem deduplicar', () {
      expect(
        collectCanonicalContractPublicNumbers('CTR-2026-0001 e ctr-2026-0001'),
        ['CTR-2026-0001', 'CTR-2026-0001'],
      );
    });

    test('não confunde ORC com CTR', () {
      expect(extractContractPublicNumber('ORC-2026-0001'), isNull);
      expect(extractContractPublicNumber('CTR-2026-0001'), 'CTR-2026-0001');
    });
  });
}
