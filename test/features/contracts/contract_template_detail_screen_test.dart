import 'package:eventpro/core/widgets/app_text_field.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/providers/contract_template_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

void main() {
  testWidgets('new mode creates a template with a clause from the library', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates/new',
      libraryItems: [
        buildTestLibraryItem(id: 'lib-1', title: 'Objeto do contrato'),
        buildTestLibraryItem(
          id: 'lib-2',
          title: 'Valor do evento',
          position: 2,
        ),
      ],
    );

    expect(find.text('NOVO MODELO'), findsOneWidget);
    expect(find.text('JURÍDICO > MODELO DE CONTRATO'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('contract_template_form_name')),
      'Casamento Premium',
    );
    await tester.enterText(
      find.byKey(const Key('contract_template_form_description')),
      'Modelo para casamentos',
    );

    await tester.tap(find.byKey(const Key('contract_template_add_clause')));
    await tester.pumpAndSettle();
    expect(find.text('Adicionar cláusula da Biblioteca'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('contract_template_clause_pick_lib-2')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('contract_template_clause_row_lib-2')),
      findsOneWidget,
    );
    expect(find.text('OBRIGATÓRIA'), findsOneWidget);

    await tester.tap(find.byKey(const Key('contract_template_form_save')));
    await tester.pumpAndSettle();

    final templates = container.read(contractTemplateProvider).value!;
    final created = templates.firstWhere((t) => t.name == 'Casamento Premium');
    expect(created.description, 'Modelo para casamentos');
    expect(created.category, ContractTemplateCategory.geral);
    expect(created.active, isTrue);
    expect(created.clauses, hasLength(1));
    expect(created.clauses.single.libraryClauseId, 'lib-2');
    expect(created.clauses.single.position, 1);
    expect(created.clauses.single.templateId, created.id);
  });

  testWidgets(
    'edit mode hydrates, toggles mandatory, reorders, removes and adds',
    (tester) async {
      final container = await pumpContractsApp(
        tester,
        initialLocation: '/contracts/templates/template-1',
        templates: [
          buildTestTemplate(
            id: 'template-1',
            name: 'Casamento',
            clauses: [
              buildTestTemplateClause(
                templateId: 'template-1',
                libraryClauseId: 'lib-1',
                position: 1,
              ),
              buildTestTemplateClause(
                templateId: 'template-1',
                libraryClauseId: 'lib-2',
                position: 2,
              ),
            ],
          ),
        ],
        libraryItems: [
          buildTestLibraryItem(id: 'lib-1', title: 'Objeto do contrato'),
          buildTestLibraryItem(
            id: 'lib-2',
            title: 'Valor do evento',
            position: 2,
          ),
          buildTestLibraryItem(id: 'lib-3', title: 'Foro', position: 3),
        ],
      );

      expect(find.text('EDITAR MODELO'), findsOneWidget);
      expect(
        tester
            .widget<AppTextField>(
              find.byKey(const Key('contract_template_form_name')),
            )
            .controller!
            .text,
        'Casamento',
      );

      Future<void> scrollTo(Finder finder) async {
        await tester.dragUntilVisible(
          finder,
          find.byKey(const Key('contract_template_detail_list')),
          const Offset(0, -160),
        );
        await tester.pumpAndSettle();
      }

      await scrollTo(
        find.byKey(const Key('contract_template_clause_row_lib-2')),
      );
      expect(
        find.byKey(const Key('contract_template_clause_row_lib-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('contract_template_clause_row_lib-2')),
        findsOneWidget,
      );

      // Toggle obrigatória → opcional na lib-1.
      await scrollTo(
        find.byKey(const Key('contract_template_clause_mandatory_lib-1')),
      );
      await tester.tap(
        find.byKey(const Key('contract_template_clause_mandatory_lib-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('OPCIONAL'), findsOneWidget);

      // Reordenar: move lib-1 para baixo.
      await tester.tap(
        find.byKey(const Key('contract_template_clause_down_lib-1')),
      );
      await tester.pumpAndSettle();
      final lib2Top = tester.getTopLeft(
        find.byKey(const Key('contract_template_clause_row_lib-2')),
      );
      final lib1Top = tester.getTopLeft(
        find.byKey(const Key('contract_template_clause_row_lib-1')),
      );
      expect(lib2Top.dy, lessThan(lib1Top.dy));

      // Remover lib-2.
      await tester.tap(
        find.byKey(const Key('contract_template_clause_remove_lib-2')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('contract_template_clause_row_lib-2')),
        findsNothing,
      );

      // Adicionar lib-3 da biblioteca.
      await scrollTo(find.byKey(const Key('contract_template_add_clause')));
      await tester.tap(find.byKey(const Key('contract_template_add_clause')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('contract_template_clause_pick_lib-3')),
      );
      await tester.pumpAndSettle();

      await scrollTo(find.byKey(const Key('contract_template_form_save')));
      await tester.tap(find.byKey(const Key('contract_template_form_save')));
      await tester.pumpAndSettle();

      final updated = container
          .read(contractTemplateProvider)
          .value!
          .firstWhere((t) => t.id == 'template-1');
      expect(updated.clauses.map((c) => c.libraryClauseId).toList(), [
        'lib-1',
        'lib-3',
      ]);
      expect(updated.clauses.first.isMandatory, isFalse);
      expect(updated.clauses.map((c) => c.position).toList(), [1, 2]);
    },
  );

  testWidgets('save without a name shows a validation error', (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates/new',
      libraryItems: [
        buildTestLibraryItem(id: 'lib-1', title: 'Objeto do contrato'),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_template_form_save')));
    await tester.pumpAndSettle();

    expect(
      find.text('Informe um nome para o modelo de contrato'),
      findsOneWidget,
    );
    // Permanece na tela de edição.
    expect(find.text('NOVO MODELO'), findsOneWidget);
  });
}
