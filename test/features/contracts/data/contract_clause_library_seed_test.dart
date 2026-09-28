import 'package:eventpro/features/contracts/data/contract_clause_library_seed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ContractClauseLibrarySeed', () {
    test('contains the 16 initial professional clauses', () {
      expect(ContractClauseLibrarySeed.items, hasLength(16));
    });

    test('has unique ids and sequential positions 1..16', () {
      final ids = ContractClauseLibrarySeed.items.map((item) => item.id);
      expect(ids.toSet(), hasLength(16));
      expect(ids, isNot(contains('')));

      final positions = ContractClauseLibrarySeed.items
          .map((item) => item.position)
          .toList();
      expect(positions, List.generate(16, (index) => index + 1));
    });

    test('every clause has title, summary and non-empty content', () {
      for (final item in ContractClauseLibrarySeed.items) {
        expect(item.title.trim(), isNotEmpty, reason: '${item.id} title');
        expect(item.summary.trim(), isNotEmpty, reason: '${item.id} summary');
        expect(item.content.trim(), isNotEmpty, reason: '${item.id} content');
      }
    });

    test('covers the 16 expected clause titles', () {
      const expected = [
        'OBJETO DO CONTRATO',
        'SERVIÇOS CONTRATADOS',
        'VALOR E CONDIÇÕES DE PAGAMENTO',
        'PRAZO E VALIDADE',
        'MONTAGEM, DESMONTAGEM E OPERAÇÃO',
        'RESPONSABILIDADES DA CONTRATADA',
        'RESPONSABILIDADES DO CONTRATANTE',
        'ALTERAÇÕES NO EVENTO',
        'CANCELAMENTO E RESCISÃO',
        'ATRASOS OU INADIMPLÊNCIA',
        'DANOS A EQUIPAMENTOS',
        'INFRAESTRUTURA E ACESSO AO LOCAL',
        'FORÇA MAIOR',
        'USO DE IMAGEM',
        'DISPOSIÇÕES GERAIS',
        'FORO',
      ];
      final titles = ContractClauseLibrarySeed.items.map((item) => item.title);
      expect(titles, containsAll(expected));
    });

    test(
      'professional event-services wording is parameterized with variables',
      () {
        const variables = [
          '{{cliente}}',
          '{{contratada}}',
          '{{evento}}',
          '{{data_evento}}',
          '{{local_evento}}',
          '{{valor_total}}',
          '{{numero_contrato}}',
          '{{numero_orcamento}}',
          '{{forma_pagamento}}',
        ];
        final allContent = ContractClauseLibrarySeed.items
            .map((item) => item.content)
            .join('\n');

        // As variáveis devem aparecer no seed (não é um texto fixo por evento).
        for (final variable in variables) {
          expect(
            allContent.contains(variable),
            isTrue,
            reason: 'variável $variable deveria aparecer no seed',
          );
        }
      },
    );

    test('no fictitious event/client names are baked into the seed', () {
      const forbidden = [
        'Evento Prime',
        'Ana Souza',
        'Maria Silva',
        'Festival',
        'Casamento da Maria',
      ];
      final allText = ContractClauseLibrarySeed.items
          .map((item) => '${item.title} ${item.summary} ${item.content}')
          .join('\n');
      for (final name in forbidden) {
        expect(allText.contains(name), isFalse, reason: name);
      }
    });
  });
}
