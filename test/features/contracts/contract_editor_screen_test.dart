import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

Quote _buildEditableQuote() {
  final now = DateTime(2026, 7, 13, 10);
  return Quote(
    id: 'quote-1',
    number: 'ORC-2026-0016',
    status: QuoteStatus.approved,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.company,
      displayName: 'Marcelo PP Produções',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Festa Corporativa',
      date: DateTime(2026, 9, 20),
      startTime: '18:00',
      endTime: '23:00',
      venueName: 'Espaço Prime',
      addressSummary: 'Av. Principal, 1000',
    ),
    items: const [],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 890000,
    paymentTerms: '30% de sinal e saldo em até 30 dias após o evento',
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.approved,
        changedAt: now,
      ),
    ],
    createdAt: now,
    updatedAt: now,
    approvedAt: now,
  );
}

Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 150,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  final now = DateTime(2026, 7, 17, 12);

  testWidgets('editor lists real clauses with reorder and remove actions',
      (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
        ),
      ],
      clauses: [
        ContractClause(
          id: 'cl-1',
          contractId: 'c-1',
          position: 1,
          title: 'DA CONTRATAÇÃO',
          content: 'Objeto do contrato.',
          createdAt: now,
          updatedAt: now,
        ),
        ContractClause(
          id: 'cl-2',
          contractId: 'c-1',
          position: 2,
          title: 'DO PRAZO',
          content: 'Vigência.',
          createdAt: now,
          updatedAt: now,
        ),
      ],
      initialLocation: '/contracts/c-1/edit',
    );

    expect(find.text('EDITAR CONTRATO CTR-2026-0001'), findsOneWidget);
    expect(find.text('DA CONTRATAÇÃO'), findsOneWidget);
    expect(find.text('DO PRAZO'), findsOneWidget);
    expect(find.text('ESPECÍFICA'), findsNWidgets(2));
    expect(
      find.byKey(const Key('contract_clause_edit_cl-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_clause_remove_cl-1')),
      findsOneWidget,
    );

    await _scrollTo(
      tester,
      find.byKey(const Key('contract_editor_add_specific')),
    );
    expect(
      find.byKey(const Key('contract_editor_add_specific')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_editor_add_library')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_editor_save')),
      findsOneWidget,
    );
  });

  testWidgets('editor removes a clause after confirmation', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
        ),
      ],
      clauses: [
        ContractClause(
          id: 'cl-1',
          contractId: 'c-1',
          position: 1,
          title: 'DA CONTRATAÇÃO',
          content: 'Objeto do contrato.',
          createdAt: now,
          updatedAt: now,
        ),
      ],
      initialLocation: '/contracts/c-1/edit',
    );

    expect(find.text('DA CONTRATAÇÃO'), findsOneWidget);

    await _scrollTo(
      tester,
      find.byKey(const Key('contract_clause_remove_cl-1')),
    );
    await tester.tap(
      find.byKey(const Key('contract_clause_remove_cl-1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Remover cláusula'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('contract_clause_remove_confirm')),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Este contrato ainda não possui cláusulas'));
    expect(find.text('Este contrato ainda não possui cláusulas'), findsOneWidget);
  });

  testWidgets('editor adds a specific clause through the form', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
        ),
      ],
      initialLocation: '/contracts/c-1/edit',
    );

    await _scrollTo(tester, find.text('Este contrato ainda não possui cláusulas'));
    expect(find.text('Este contrato ainda não possui cláusulas'), findsOneWidget);

    await _scrollTo(
      tester,
      find.byKey(const Key('contract_editor_add_specific')),
    );
    await tester.tap(
      find.byKey(const Key('contract_editor_add_specific')),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('contract_clause_form_title')),
      'DA EXECUÇÃO',
    );
    await tester.enterText(
      find.byKey(const Key('contract_clause_form_content')),
      'A contratada executará os serviços no local combinado.',
    );
    await tester.tap(find.byKey(const Key('contract_clause_form_submit')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('DA EXECUÇÃO'));
    expect(find.text('DA EXECUÇÃO'), findsOneWidget);
    expect(find.text('ESPECÍFICA'), findsOneWidget);
  });

  testWidgets('editor applies an active library clause as a copy',
      (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
        ),
      ],
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'DA CONTRATAÇÃO E DO OBJETO',
          content: 'Cláusula padrão da biblioteca.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      initialLocation: '/contracts/c-1/edit',
    );

    await _scrollTo(
      tester,
      find.byKey(const Key('contract_editor_add_library')),
    );
    await tester.tap(
      find.byKey(const Key('contract_editor_add_library')),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('contract_library_pick_lib-1')),
    );
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('DA CONTRATAÇÃO E DO OBJETO'));
    expect(find.text('DA CONTRATAÇÃO E DO OBJETO'), findsOneWidget);
    expect(find.text('Cláusula padrão da biblioteca.'), findsOneWidget);
    expect(find.text('BIBLIOTECA'), findsOneWidget);
  });

  testWidgets('editor shows commercial data from quote as read-only context',
      (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          notes: 'Observação inicial',
        ),
      ],
      quotes: [_buildEditableQuote()],
      initialLocation: '/contracts/c-1/edit',
    );

    expect(find.text('DADOS DO CONTRATO'), findsOneWidget);
    expect(find.text('CLIENTE'), findsOneWidget);
    expect(find.text('Marcelo PP Produções'), findsOneWidget);
    expect(find.text('EVENTO'), findsOneWidget);
    expect(find.text('Festa Corporativa'), findsOneWidget);
    expect(find.text('DATA DO EVENTO'), findsOneWidget);
    expect(find.text('HORÁRIO'), findsOneWidget);
    expect(find.text('18:00 – 23:00'), findsOneWidget);
    expect(find.text('LOCAL'), findsOneWidget);
    expect(find.text('Espaço Prime'), findsOneWidget);
    expect(find.text('ORÇAMENTO'), findsOneWidget);
    expect(find.text('ORC-2026-0016'), findsOneWidget);
    expect(find.text('VALOR'), findsOneWidget);
    expect(find.text('R\$ 8.900,00'), findsOneWidget);
    expect(find.text('FORMA DE PAGAMENTO'), findsOneWidget);
    expect(
      find.text('30% de sinal e saldo em até 30 dias após o evento'),
      findsOneWidget,
    );
    expect(find.text('Observação inicial'), findsOneWidget);
    expect(
      find.byKey(const Key('contract_editor_notes')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_editor_save')),
      findsOneWidget,
    );
  });

  testWidgets('editor saves observações and returns to detail',
      (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
      quotes: [_buildEditableQuote()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    // O detalhe é uma página longa: rola até a ação principal.
    await _scrollTo(tester, find.byKey(const Key('contract_detail_edit')));
    await tester.tap(find.byKey(const Key('contract_detail_edit')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('contract_editor_notes')),
      'Notas de teste do contrato',
    );
    await _scrollTo(
      tester,
      find.byKey(const Key('contract_editor_save')),
    );
    await tester.tap(find.byKey(const Key('contract_editor_save')));
    await tester.pumpAndSettle();

    // De volta ao detalhe, com a observação salva e refletida.
    await _scrollTo(
      tester,
      find.text('Notas de teste do contrato'),
      delta: -150,
    );
    expect(find.byKey(const Key('contract_detail_card')), findsOneWidget);
    expect(find.text('Notas de teste do contrato'), findsOneWidget);
  });

  testWidgets('signed contract editor is frozen and offers no edits',
      (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.signed,
        ),
      ],
      initialLocation: '/contracts/c-1/edit',
    );

    expect(
      find.byKey(const Key('contract_editor_frozen_notice')),
      findsOneWidget,
    );
    expect(
      find.text('DOCUMENTO CONGELADO'),
      findsOneWidget,
    );
    expect(
      find.text('Alterações futuras somente por aditivo ou revisão.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_editor_add_specific')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('contract_editor_add_library')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('contract_editor_save')),
      findsNothing,
    );
    final notesField = tester.widget<TextFormField>(
      find.descendant(
        of: find.byKey(const Key('contract_editor_notes')),
        matching: find.byType(TextFormField),
      ),
    );
    expect(notesField.enabled, isFalse);
  });

  testWidgets('sent contract editor is read-only', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.sent,
        ),
      ],
      initialLocation: '/contracts/c-1/edit',
    );

    expect(
      find.textContaining('já foi enviado ao cliente'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_editor_add_specific')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('contract_editor_save')),
      findsNothing,
    );
  });
}
