import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/providers/invoice_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'billing_test_helpers.dart';

void main() {
  testWidgets('issues draft invoice from detail actions', (tester) async {
    final container = await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.draft,
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    expect(find.byKey(const Key('invoice_detail_issue')), findsOneWidget);
    expect(find.byKey(const Key('invoice_detail_mark_paid')), findsNothing);

    await tester.tap(find.byKey(const Key('invoice_detail_issue')));
    await tester.pumpAndSettle();

    final invoices = container.read(invoiceProvider).value!;
    expect(invoices.single.status, InvoiceStatus.issued);
  });

  testWidgets('cancels issued invoice from detail', (tester) async {
    final container = await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.issued,
          issueDate: DateTime(2026, 7, 16),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    await tester.tap(find.byKey(const Key('invoice_detail_cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invoice_cancel_confirm')));
    await tester.pumpAndSettle();

    final invoices = container.read(invoiceProvider).value!;
    expect(invoices.single.status, InvoiceStatus.cancelled);
  });

  testWidgets(
    'draft exposes Editar and Excluir; delete removes after confirm',
    (tester) async {
      final container = await pumpBillingApp(
        tester,
        invoices: [
          buildTestInvoice(
            id: 'i-1',
            invoiceNumber: 'INV-2026-0001',
            status: InvoiceStatus.draft,
          ),
        ],
        items: [buildTestInvoiceItem(invoiceId: 'i-1')],
        initialLocation: '/invoices/i-1',
      );

      expect(find.byKey(const Key('invoice_detail_edit')), findsOneWidget);
      expect(find.byKey(const Key('invoice_detail_delete')), findsOneWidget);

      await tester.tap(find.byKey(const Key('invoice_detail_delete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('invoice_delete_confirm')), findsOneWidget);
      await tester.tap(find.byKey(const Key('invoice_delete_confirm')));
      await tester.pumpAndSettle();

      final invoices = container.read(invoiceProvider).value!;
      expect(invoices, isEmpty);
    },
  );

  testWidgets('paid invoice has no edit/delete (read only)', (tester) async {
    await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.paid,
          issueDate: DateTime(2026, 7, 16),
          paidAt: DateTime(2026, 7, 17),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    expect(find.byKey(const Key('invoice_detail_edit')), findsNothing);
    expect(find.byKey(const Key('invoice_detail_delete')), findsNothing);
  });

  testWidgets('paid invoice shows Estornar pagamento; confirming moves paid → '
      'reversed, keeps paidAt, records reversedAt and hides the action', (
    tester,
  ) async {
    final container = await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.paid,
          issueDate: DateTime(2026, 7, 16),
          paidAt: DateTime(2026, 7, 17),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    // Botão de estorno visível somente para invoice paga.
    expect(find.byKey(const Key('invoice_detail_reverse')), findsOneWidget);
    expect(find.byKey(const Key('invoice_detail_mark_paid')), findsNothing);
    expect(find.byKey(const Key('invoice_detail_cancel')), findsNothing);

    // Diálogo de confirmação: informações exigidas.
    await tester.tap(find.byKey(const Key('invoice_detail_reverse')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invoice_reverse_confirm')), findsOneWidget);
    expect(find.text('Estornar pagamento'), findsWidgets);
    expect(find.textContaining('INV-2026-0001'), findsWidgets);
    expect(find.textContaining('histórico será preservado'), findsOneWidget);

    await tester.tap(find.byKey(const Key('invoice_reverse_confirm')));
    await tester.pumpAndSettle();

    final invoices = container.read(invoiceProvider).value!;
    final invoice = invoices.single;
    expect(invoice.status, InvoiceStatus.reversed);
    expect(invoice.paidAt, DateTime(2026, 7, 17));
    expect(invoice.reversedAt, isNotNull);

    // Após o sucesso a ação desaparece e o estado é refletido na tela.
    expect(find.byKey(const Key('invoice_detail_reverse')), findsNothing);
    expect(find.textContaining('Estornada em'), findsOneWidget);
  });

  testWidgets('cancelling the confirm dialog keeps the invoice paid', (
    tester,
  ) async {
    final container = await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.paid,
          issueDate: DateTime(2026, 7, 16),
          paidAt: DateTime(2026, 7, 17),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    await tester.tap(find.byKey(const Key('invoice_detail_reverse')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    final invoices = container.read(invoiceProvider).value!;
    expect(invoices.single.status, InvoiceStatus.paid);
    expect(find.byKey(const Key('invoice_detail_reverse')), findsOneWidget);
  });

  testWidgets('reversed invoice is terminal: shows status, no actions at all', (
    tester,
  ) async {
    await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.reversed,
          issueDate: DateTime(2026, 7, 16),
          paidAt: DateTime(2026, 7, 17),
          reversedAt: DateTime(2026, 7, 18),
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    expect(find.textContaining('Estornada em'), findsOneWidget);
    expect(find.byKey(const Key('invoice_detail_reverse')), findsNothing);
    expect(find.byKey(const Key('invoice_detail_mark_paid')), findsNothing);
    expect(find.byKey(const Key('invoice_detail_cancel')), findsNothing);
    expect(find.byKey(const Key('invoice_detail_edit')), findsNothing);
    expect(find.byKey(const Key('invoice_detail_delete')), findsNothing);
  });

  testWidgets('editing a draft opens the editable form with saved values', (
    tester,
  ) async {
    await pumpBillingApp(
      tester,
      invoices: [
        buildTestInvoice(
          id: 'i-1',
          invoiceNumber: 'INV-2026-0001',
          status: InvoiceStatus.draft,
        ),
      ],
      items: [buildTestInvoiceItem(invoiceId: 'i-1')],
      initialLocation: '/invoices/i-1',
    );

    await tester.tap(find.byKey(const Key('invoice_detail_edit')));
    await tester.pumpAndSettle();

    // Campos do topo do formulário — provam que a tela de edição carregou.
    expect(find.byKey(const Key('edit_invoice_form_type')), findsOneWidget);
    expect(find.byKey(const Key('edit_invoice_form_due_date')), findsOneWidget);

    // O botão Salvar fica no fim da ListView, que só constrói os filhos
    // visíveis; no viewport de teste é preciso rolar até ele.
    await tester.dragUntilVisible(
      find.byKey(const Key('edit_invoice_form_save')),
      find.byType(ListView).last,
      const Offset(0, -300),
    );
    expect(find.byKey(const Key('edit_invoice_form_save')), findsOneWidget);
    expect(find.text('Editar faturamento'), findsWidgets);
  });
}
