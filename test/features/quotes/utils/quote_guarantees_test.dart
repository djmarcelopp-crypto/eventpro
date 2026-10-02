// GARANTIAS DO ORÇAMENTO — fonte única da verdade.
//
// A regra do sistema é: o texto do orçamento SUBSTITUI as garantias padrão;
// quando ele está vazio, as garantias padrão são apresentadas. Nunca as duas.
import 'package:eventpro/features/quotes/utils/quote_guarantees.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuoteGuarantees — fonte única das garantias', () {
    test('a lista padrão continua sendo a de sempre', () {
      expect(QuoteGuarantees.defaultItems.length, 5);
      expect(
        QuoteGuarantees.defaultItems.map((item) => item.$1).toList(),
        [
          'Equipe técnica',
          'Equipamentos reserva',
          'Atendimento',
          'Segurança',
          'Garantia de execução',
        ],
      );
      expect(
        QuoteGuarantees.defaultItems.every((item) => item.$2.isNotEmpty),
        isTrue,
        reason: 'todo card padrão tem título e descrição',
      );
    });

    test('sem texto próprio (null, vazio ou só espaços) não há itens', () {
      for (final raw in <String?>[null, '', '   ', '\n\n', ' \n \t ']) {
        expect(
          QuoteGuarantees.ownItems(raw),
          isNull,
          reason: 'raw=${raw?.replaceAll('\n', r'\n')}',
        );
      }
    });

    test('texto próprio vira uma garantia por linha não vazia, sem descrição', () {
      expect(
        QuoteGuarantees.ownItems(
          '\n  Gerador reserva no local. \n\n Seguro incluso. \n',
        ),
        [('Gerador reserva no local.', ''), ('Seguro incluso.', '')],
      );
    });

    test('vazio cai no padrão; preenchido substitui o padrão', () {
      expect(
        QuoteGuarantees.effectiveItems(null),
        same(QuoteGuarantees.defaultItems),
      );
      expect(
        QuoteGuarantees.effectiveItems('   '),
        same(QuoteGuarantees.defaultItems),
      );
      expect(QuoteGuarantees.effectiveItems('Gerador reserva no local.'), [
        ('Gerador reserva no local.', ''),
      ]);
    });

    test('as garantias nunca duplicam: o texto próprio não soma o padrão', () {
      final items = QuoteGuarantees.effectiveItems(
        'Equipe técnica\nGerador reserva no local.',
      );

      expect(items.length, 2);
      expect(
        items.map((item) => item.$1).toSet().length,
        items.length,
        reason: 'nenhuma garantia repetida',
      );
      expect(
        items.map((item) => item.$1),
        isNot(contains('Equipamentos reserva')),
        reason: 'o padrão fica fora quando o orçamento traz o próprio texto',
      );
    });
  });
}
