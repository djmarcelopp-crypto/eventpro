import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/providers/contract_template_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

void main() {
  testWidgets('lists templates with category, clause count and status', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates',
      templates: [
        buildTestTemplate(
          id: 'template-1',
          name: 'Casamento',
          category: ContractTemplateCategory.casamento,
          clauses: [
            buildTestTemplateClause(
              templateId: 'template-1',
              libraryClauseId: 'lib-1',
            ),
            buildTestTemplateClause(
              templateId: 'template-1',
              libraryClauseId: 'lib-2',
              position: 2,
            ),
          ],
        ),
      ],
    );

    expect(find.text('Casamento'), findsNWidgets(2));
    expect(find.text('2 cláusulas'), findsOneWidget);
    expect(find.text('ATIVO'), findsOneWidget);
    expect(
      find.byKey(const Key('contract_template_edit_template-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_template_duplicate_template-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_template_toggle_template-1')),
      findsOneWidget,
    );
  });

  testWidgets('creates a new template via notifier', (tester) async {
    final container = await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates',
      templates: [buildTestTemplate(name: 'Padrão')],
    );

    expect(find.text('Padrão'), findsOneWidget);
    expect(find.byKey(const Key('contract_template_add')), findsOneWidget);

    final now = DateTime(2026, 7, 17);
    final result = await container
        .read(contractTemplateProvider.notifier)
        .addTemplate(
          ContractTemplate(
            id: '',
            name: 'Premium',
            createdAt: now,
            updatedAt: now,
          ),
        );
    expect(result.isSuccess, isTrue);
    await tester.pumpAndSettle();

    final templates = container.read(contractTemplateProvider).value!;
    expect(templates.map((t) => t.name), containsAll(['Padrão', 'Premium']));
    expect(find.text('Premium'), findsOneWidget);
  });

  testWidgets('new template button opens the detail screen', (tester) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates',
      templates: [buildTestTemplate(name: 'Padrão')],
    );

    await tester.tap(find.byKey(const Key('contract_template_new_button')));
    await tester.pumpAndSettle();

    expect(find.text('NOVO MODELO'), findsOneWidget);
    expect(
      find.byKey(const Key('contract_template_form_name')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('contract_template_form_save')),
      findsOneWidget,
    );
  });

  testWidgets('edit button opens the detail screen for the template', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates',
      templates: [buildTestTemplate(id: 'template-1', name: 'Casamento')],
    );

    await tester.tap(
      find.byKey(const Key('contract_template_edit_template-1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('EDITAR MODELO'), findsOneWidget);
    expect(find.text('Casamento'), findsOneWidget);
  });

  testWidgets('deactivates and activates a template', (tester) async {
    final container = await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates',
      templates: [buildTestTemplate(id: 'template-1', name: 'Padrão')],
    );

    await tester.tap(
      find.byKey(const Key('contract_template_toggle_template-1')),
    );
    await tester.pumpAndSettle();

    expect(
      container.read(contractTemplateProvider).value!.single.active,
      isFalse,
    );
    expect(find.text('INATIVO'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('contract_template_toggle_template-1')),
    );
    await tester.pumpAndSettle();

    expect(
      container.read(contractTemplateProvider).value!.single.active,
      isTrue,
    );
  });

  testWidgets('duplicates a template with copy name and clauses', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      initialLocation: '/contracts/templates',
      templates: [
        buildTestTemplate(
          id: 'template-1',
          name: 'Casamento',
          clauses: [
            buildTestTemplateClause(
              templateId: 'template-1',
              libraryClauseId: 'lib-1',
            ),
          ],
        ),
      ],
    );

    await tester.tap(
      find.byKey(const Key('contract_template_duplicate_template-1')),
    );
    await tester.pumpAndSettle();

    final templates = container.read(contractTemplateProvider).value!;
    expect(templates, hasLength(2));
    final copy = templates.firstWhere((t) => t.id != 'template-1');
    expect(copy.name, 'Casamento (cópia)');
    expect(copy.active, isTrue);
    expect(copy.clauses, hasLength(1));
    expect(copy.clauses.single.libraryClauseId, 'lib-1');
    expect(find.text('Casamento (cópia)'), findsOneWidget);
  });
}
