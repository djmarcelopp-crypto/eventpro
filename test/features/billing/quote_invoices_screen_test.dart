import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/providers/quote_invoice_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'billing_test_helpers.dart';

void main() {
  testWidgets('shows empty quote invoices and generates one', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: const [],
    );

    expect(find.textContaining('Nenhum faturamento'), findsOneWidget);

    await tester.tap(find.byKey(const Key('quote_invoice_generate')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('quote_invoice_form_description')),
      'Som',
    );
    await tester.enterText(
      find.byKey(const Key('quote_invoice_form_quantity')),
      '1',
    );
    await tester.enterText(
      find.byKey(const Key('quote_invoice_form_price')),
      '150,00',
    );
    await tester.tap(find.byKey(const Key('quote_invoice_form_save')));
    await tester.pumpAndSettle();

    final items = container.read(quoteInvoiceProvider('quote-1')).value!;
    expect(items, hasLength(1));
    expect(items.single.status, InvoiceStatus.issued);
    expect(
      find.byKey(const Key('quote_invoice_summary_status')),
      findsOneWidget,
    );
  });

  testWidgets('registers payment via quote invoices', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_pay_i-1')));
    await tester.pumpAndSettle();

    final items = container.read(quoteInvoiceProvider('quote-1')).value!;
    expect(items.single.status, InvoiceStatus.paid);
  });

  testWidgets('cancels via quote invoices', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-2',
          quoteId: 'quote-1',
          invoiceNumber: 'INV-2026-0002',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_cancel_i-2')));
    await tester.pumpAndSettle();

    final items = container.read(quoteInvoiceProvider('quote-1')).value!;
    expect(items.single.status, InvoiceStatus.cancelled);
  });

  testWidgets('abre o menu de ações e exclui uma fatura sem impacto '
      'financeiro, atualizando a lista', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          invoiceNumber: 'INV-2026-0005',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_actions_i-1')));
    await tester.pumpAndSettle();

    // Emitida e nunca paga: editável e excluível, mas não estornável.
    expect(
      find.byKey(const Key('quote_invoice_action_edit_i-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('quote_invoice_action_delete_i-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('quote_invoice_action_reverse_i-1')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('quote_invoice_action_delete_i-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('quote_invoice_delete_confirm')));
    await tester.pumpAndSettle();

    final items = container.read(quoteInvoiceProvider('quote-1')).value!;
    expect(items, isEmpty);
    expect(find.text('INV-2026-0005'), findsNothing);
    expect(find.textContaining('Nenhum faturamento'), findsOneWidget);
  });

  testWidgets('cancelar a confirmação de exclusão mantém a fatura na lista', (
    tester,
  ) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [buildTestInvoice(id: 'i-1', quoteId: 'quote-1')],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_actions_i-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quote_invoice_action_delete_i-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();

    expect(container.read(quoteInvoiceProvider('quote-1')).value, hasLength(1));
    expect(find.text('INV-2026-0001'), findsOneWidget);
  });

  testWidgets('fatura paga oferece apenas Estornar — nunca Excluir — e o '
      'estorno move paid → reversed atualizando a lista', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          status: InvoiceStatus.paid,
          issueDate: DateTime(2026, 7, 16),
          paidAt: DateTime(2026, 7, 17),
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_actions_i-1')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('quote_invoice_action_reverse_i-1')),
      findsOneWidget,
    );
    // Regra homologada: fatura paga não pode ser editada nem apagada.
    expect(
      find.byKey(const Key('quote_invoice_action_edit_i-1')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('quote_invoice_action_delete_i-1')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('quote_invoice_action_reverse_i-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('quote_invoice_reverse_confirm')));
    await tester.pumpAndSettle();

    final items = container.read(quoteInvoiceProvider('quote-1')).value!;
    expect(items.single.status, InvoiceStatus.reversed);
  });

  testWidgets('fatura estornada é terminal: sem menu de ações', (tester) async {
    await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          status: InvoiceStatus.reversed,
          issueDate: DateTime(2026, 7, 16),
          paidAt: DateTime(2026, 7, 17),
          reversedAt: DateTime(2026, 7, 18),
        ),
      ],
    );

    expect(find.byKey(const Key('quote_invoice_actions_i-1')), findsNothing);
    expect(find.textContaining('Estornada'), findsWidgets);
  });

  testWidgets('Editar abre o formulário com os valores salvos', (tester) async {
    await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1', description: 'Som')],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_actions_i-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quote_invoice_action_edit_i-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('edit_invoice_form_type')), findsOneWidget);
    expect(find.byKey(const Key('edit_invoice_form_due_date')), findsOneWidget);
  });

  testWidgets('oferece "+ Novo faturamento" no cabeçalho', (tester) async {
    await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: const [],
    );

    expect(find.text('Novo faturamento'), findsOneWidget);
    expect(find.byKey(const Key('quote_invoice_generate')), findsOneWidget);
  });

  testWidgets('excluir pelo DETALHE (com a tela do orçamento abaixo) remove a '
      'fatura e atualiza a lista ao voltar', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          invoiceNumber: 'INV-2026-0005',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_open_i-1')));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.byKey(const Key('invoice_detail_delete')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.tap(find.byKey(const Key('invoice_detail_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invoice_delete_confirm')));
    await tester.pumpAndSettle();

    expect(container.read(quoteInvoiceProvider('quote-1')).value, isEmpty);
    expect(find.textContaining('Nenhum faturamento'), findsOneWidget);
  });

  testWidgets('salvar a edição de uma fatura emitida reflete na lista do '
      'orçamento mantendo o status', (tester) async {
    final container = await pumpBillingApp(
      tester,
      initialLocation: '/quotes/quote-1/invoices',
      quotes: [buildTestQuote()],
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          quoteId: 'quote-1',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
    );

    await tester.tap(find.byKey(const Key('quote_invoice_actions_i-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quote_invoice_action_edit_i-1')));
    await tester.pumpAndSettle();

    // O formulário é mais alto que o viewport: rola até Observações/Salvar.
    await tester.dragUntilVisible(
      find.byKey(const Key('edit_invoice_form_notes')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.enterText(
      find.byKey(const Key('edit_invoice_form_notes')),
      'Ajustado no teste',
    );
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.byKey(const Key('edit_invoice_form_save')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    await tester.tap(find.byKey(const Key('edit_invoice_form_save')));
    await tester.pumpAndSettle();

    final items = container.read(quoteInvoiceProvider('quote-1')).value!;
    expect(items.single.notes, 'Ajustado no teste');
    expect(items.single.status, InvoiceStatus.issued);
    expect(items.single.invoiceNumber, 'INV-2026-0001');
  });
}
