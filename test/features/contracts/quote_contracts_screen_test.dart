import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/providers/quote_contract_provider.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

void main() {
  testWidgets('shows empty quote contracts and generates one', (tester) async {
    final container = await pumpContractsApp(
      tester,
      initialLocation: '/quotes/quote-1/contracts',
      quotes: [buildTestQuote()],
      contracts: const [],
      templates: [buildTestTemplate()],
    );

    expect(
      find.text('Nenhum contrato associado a este orçamento.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('quote_contract_generate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quote_contract_form_save')));
    await tester.pumpAndSettle();

    final items = container.read(quoteContractProvider('quote-1')).value!;
    expect(items, hasLength(1));
    expect(items.single.status, ContractStatus.generated);
    expect(
      find.byKey(const Key('quote_contract_summary_status')),
      findsOneWidget,
    );
  });

  testWidgets('shows dates and does not expose inline management actions', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/quotes/quote-1/contracts',
      quotes: [buildTestQuote()],
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
    );

    expect(find.textContaining('Gerado:'), findsOneWidget);

    // A lista é navegação/consulta: não deve haver ações inline de gestão
    // (excluir/cancelar). Essas ações vivem na tela de detalhes.
    expect(find.byKey(const Key('quote_contract_actions_c-1')), findsNothing);
    expect(find.text('Excluir'), findsNothing);
    expect(find.text('Cancelar contrato'), findsNothing);
  });

  testWidgets('tapping a contract card opens the contract detail screen', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/quotes/quote-1/contracts',
      quotes: [buildTestQuote()],
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('quote_contract_card_c-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('contract_detail_card')), findsOneWidget);
  });

  testWidgets('tapping the card of a cancelled contract still opens it for '
      'consultation', (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/quotes/quote-1/contracts',
      quotes: [buildTestQuote()],
      contracts: [
        buildTestContract(
          id: 'c-cancelled',
          quoteId: 'quote-1',
          status: ContractStatus.cancelled,
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('quote_contract_card_c-cancelled')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('contract_detail_card')), findsOneWidget);
    expect(find.text('Cancelado'), findsWidgets);
  });

  testWidgets('header shows the quote status (not the last contract status)', (
    tester,
  ) async {
    // Orçamento aprovado + último contrato cancelado: o cabeçalho deve mostrar
    // o status do ORÇAMENTO (Aprovado), e apenas um hint de histórico do
    // contrato. Não deve exibir "Cancelado" como status do orçamento.
    await pumpContractsApp(
      tester,
      initialLocation: '/quotes/quote-1/contracts',
      quotes: [buildTestQuote(status: QuoteStatus.approved)],
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          status: ContractStatus.cancelled,
        ),
      ],
    );

    expect(find.text('Aprovado'), findsOneWidget);
    expect(find.textContaining('Último contrato:'), findsOneWidget);
  });

  testWidgets('empty state offers a clear "GERAR PRIMEIRO CONTRATO" action', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/quotes/quote-1/contracts',
      quotes: [buildTestQuote(status: QuoteStatus.approved)],
      contracts: const [],
      templates: [buildTestTemplate()],
    );

    // O empty state deve manter a mensagem existente...
    expect(
      find.text('Nenhum contrato associado a este orçamento.'),
      findsOneWidget,
    );

    // ...e oferecer a ação central clara que abre o mesmo diálogo de geração.
    expect(find.text('GERAR PRIMEIRO CONTRATO'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('quote_contracts_empty_generate_button')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('quote_contract_form_save')), findsOneWidget);
  });
}
