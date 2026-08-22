import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12);

  testWidgets('clause library shows premium header and empty state',
      (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
    );

    expect(
      find.text('BIBLIOTECA DE CLÁUSULAS • 0'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_clause_library_search')),
      findsOneWidget,
    );
    expect(find.text('Biblioteca ainda vazia'), findsOneWidget);
    expect(
      find.textContaining('o contrato recebe uma cópia'),
      findsOneWidget,
    );
  });

  testWidgets('clause library lists real items with active badges',
      (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'DA CONTRATAÇÃO',
          content: 'Cláusula padrão de contratação.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
        ContractClauseLibraryItem(
          id: 'lib-2',
          title: 'DO CANCELAMENTO',
          content: 'Regras de rescisão.',
          active: false,
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    expect(find.text('BIBLIOTECA DE CLÁUSULAS • 2'), findsOneWidget);
    expect(find.text('DA CONTRATAÇÃO'), findsOneWidget);
    expect(find.text('DO CANCELAMENTO'), findsOneWidget);
    expect(find.text('ATIVA'), findsOneWidget);
    expect(find.text('INATIVA'), findsOneWidget);
    expect(
      find.byKey(const Key('contract_library_edit_lib-1')),
      findsOneWidget,
    );
  });

  testWidgets('clause library search filters items', (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'DA CONTRATAÇÃO',
          content: 'Objeto do contrato.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
        ContractClauseLibraryItem(
          id: 'lib-2',
          title: 'DO CANCELAMENTO',
          content: 'Rescisão antecipada.',
          active: true,
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.enterText(
      find.byKey(const Key('contract_clause_library_search')),
      'rescisão',
    );
    await tester.pumpAndSettle();

    expect(find.text('DO CANCELAMENTO'), findsOneWidget);
    expect(find.text('DA CONTRATAÇÃO'), findsNothing);
  });

  testWidgets('clause library delete asks for confirmation and removes item',
      (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'DA CONTRATAÇÃO',
          content: 'Cláusula padrão.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.tap(
      find.byKey(const Key('contract_library_delete_lib-1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Excluir cláusula'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('contract_library_delete_confirm')),
    );
    await tester.pumpAndSettle();

    expect(find.text('BIBLIOTECA DE CLÁUSULAS • 0'), findsOneWidget);
    expect(find.text('Biblioteca ainda vazia'), findsOneWidget);
  });

  testWidgets('clause library filters by applicability', (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-geral',
          title: 'OBJETO DO CONTRATO',
          content: 'Objeto.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
        ContractClauseLibraryItem(
          id: 'lib-casamento',
          title: 'USO DE IMAGEM',
          content: 'Imagens do evento.',
          applicability: ContractClauseApplicability.casamento,
          active: true,
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
        ContractClauseLibraryItem(
          id: 'lib-show',
          title: 'FORO',
          content: 'Foro competente.',
          applicability: ContractClauseApplicability.show,
          active: true,
          position: 2,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    expect(find.text('OBJETO DO CONTRATO'), findsOneWidget);
    expect(find.text('USO DE IMAGEM'), findsOneWidget);
    expect(find.text('FORO'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('contract_library_filter_casamento')),
    );
    await tester.pumpAndSettle();

    expect(find.text('USO DE IMAGEM'), findsOneWidget);
    expect(find.text('OBJETO DO CONTRATO'), findsNothing);
    expect(find.text('FORO'), findsNothing);

    // Volta para Todos e reexibe a lista completa.
    await tester.tap(
      find.byKey(const Key('contract_library_filter_todos')),
    );
    await tester.pumpAndSettle();

    expect(find.text('OBJETO DO CONTRATO'), findsOneWidget);
    expect(find.text('USO DE IMAGEM'), findsOneWidget);
    expect(find.text('FORO'), findsOneWidget);
  });

  testWidgets('clause library shows applicability badge and summary',
      (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-casamento',
          title: 'USO DE IMAGEM',
          content: 'Texto completo da cláusula.',
          summary: 'Resumo curto da cláusula.',
          applicability: ContractClauseApplicability.casamento,
          active: true,
          position: 1,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    expect(find.text('Resumo curto da cláusula.'), findsOneWidget);
    expect(find.text('APLICA-SE A: CASAMENTO'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
  });

  testWidgets('clause library form allows editing summary and applicability',
      (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/clauses',
      libraryItems: [
        ContractClauseLibraryItem(
          id: 'lib-1',
          title: 'OBJETO DO CONTRATO',
          content: 'Objeto.',
          active: true,
          position: 0,
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_library_edit_lib-1')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('contract_clause_form_summary')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_clause_form_applicability')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('contract_clause_form_summary')),
      'Resumo editado',
    );
    await tester.tap(find.byKey(const Key('contract_clause_form_submit')));
    await tester.pumpAndSettle();

    expect(find.text('Resumo editado'), findsOneWidget);
  });
}
