import 'package:eventpro/features/billing/models/invoice_item_input.dart';
import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/models/invoice_type.dart';
import 'package:eventpro/features/billing/utils/invoice_service.dart';
import 'package:eventpro/features/billing/utils/invoice_status_transitions.dart';
import 'package:eventpro/features/billing/utils/invoice_workflow_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import '../billing_test_helpers.dart';
import '../fakes/fake_invoice_item_repository.dart';
import '../fakes/fake_invoice_repository.dart';

void main() {
  late FakeInvoiceRepository invoiceRepository;
  late FakeInvoiceItemRepository itemRepository;
  late FakeQuoteRepository quoteRepository;
  late InvoiceService invoiceService;
  late InvoiceWorkflowService workflow;
  final now = DateTime(2026, 7, 17, 12);

  setUp(() {
    invoiceRepository = FakeInvoiceRepository();
    itemRepository = FakeInvoiceItemRepository();
    quoteRepository = FakeQuoteRepository(initialQuotes: [buildTestQuote()]);
    invoiceService = InvoiceService(
      invoiceRepository: invoiceRepository,
      itemRepository: itemRepository,
      quoteRepository: quoteRepository,
      clock: () => now,
    );
    workflow = InvoiceWorkflowService(
      invoiceService: invoiceService,
      invoiceRepository: invoiceRepository,
    );
  });

  group('delegates matrix to InvoiceStatusTransitions', () {
    test('mirrors canTransition and wouldRegress', () {
      for (final from in InvoiceStatus.values) {
        for (final to in InvoiceStatus.values) {
          expect(
            workflow.canTransition(from, to),
            InvoiceStatusTransitions.canTransition(from, to),
          );
          expect(
            workflow.wouldRegress(from, to),
            InvoiceStatusTransitions.wouldRegress(from, to),
          );
        }
      }
    });
  });

  group('summarize', () {
    test('draft can issue/cancel AND edit/delete', () {
      final summary = workflow.summarize(
        buildTestInvoice(status: InvoiceStatus.draft),
      );
      expect(summary.canIssue, isTrue);
      expect(summary.canMarkPaid, isFalse);
      expect(summary.canCancel, isTrue);
      expect(summary.canReverse, isFalse);
      // Draft is the only editable/buildable state and can be deleted.
      expect(summary.canEdit, isTrue);
      expect(summary.canDelete, isTrue);
      expect(summary.isFinal, isFalse);
      expect(summary.nextStatus, InvoiceStatus.issued);
      expect(summary.blockReason, 'Emissão necessária antes do pagamento');
    });

    test('issued can pay/cancel AND edit (no financial revenue yet); deletable '
        'because no payment was ever recorded', () {
      final summary = workflow.summarize(
        buildTestInvoice(status: InvoiceStatus.issued),
      );
      expect(summary.canIssue, isFalse);
      expect(summary.canMarkPaid, isTrue);
      expect(summary.canCancel, isTrue);
      expect(summary.canReverse, isFalse);
      // The automatic revenue is created only on `paid`, so an issued invoice
      // has no financial footprint and may still be corrected.
      expect(summary.canEdit, isTrue);
      expect(summary.canDelete, isTrue);
      expect(summary.isFinal, isFalse);
      expect(summary.nextStatus, InvoiceStatus.paid);
    });

    test(
      'paid can be reversed (estorno é o happy-path); never edited/deleted',
      () {
        final paid = workflow.summarize(
          buildTestInvoice(status: InvoiceStatus.paid),
        );
        expect(paid.isFinal, isFalse); // ainda há estorno disponível
        expect(paid.canIssue, isFalse);
        expect(paid.canMarkPaid, isFalse);
        expect(paid.canCancel, isFalse);
        expect(paid.canReverse, isTrue);
        expect(paid.canEdit, isFalse);
        expect(paid.canDelete, isFalse);
        expect(paid.nextStatus, InvoiceStatus.reversed);
        expect(paid.blockReason, isNull);
      },
    );

    test('reversed is terminal — nothing to do, never edited nor deleted', () {
      final reversed = workflow.summarize(
        buildTestInvoice(status: InvoiceStatus.reversed),
      );
      expect(reversed.isFinal, isTrue);
      expect(reversed.allowedNextStatuses, isEmpty);
      expect(reversed.canIssue, isFalse);
      expect(reversed.canMarkPaid, isFalse);
      expect(reversed.canCancel, isFalse);
      expect(reversed.canReverse, isFalse);
      expect(reversed.canEdit, isFalse);
      expect(reversed.canDelete, isFalse);
      expect(reversed.blockReason, 'Faturamento estornado');
    });

    test('cancelled is final and deletable (never paid)', () {
      final cancelled = workflow.summarize(
        buildTestInvoice(status: InvoiceStatus.cancelled),
      );
      expect(cancelled.isFinal, isTrue);
      expect(cancelled.canEdit, isFalse);
      expect(cancelled.canDelete, isTrue);
      expect(cancelled.canReverse, isFalse);
      expect(cancelled.blockReason, 'Faturamento cancelado');
    });
  });

  group('advance coordination', () {
    test('coordinates draft → issued → paid → reversed', () async {
      final created = await invoiceService.create(
        quoteId: 'quote-1',
        type: InvoiceType.service,
        items: const [
          InvoiceItemInput(
            description: 'Som',
            quantity: 1,
            unitPriceCents: 10000,
          ),
        ],
      );
      expect(created.isSuccess, isTrue);

      final issued = await workflow.issue(created.invoice!.id);
      expect(issued.isSuccess, isTrue);
      expect(issued.invoice!.status, InvoiceStatus.issued);

      final paid = await workflow.markPaid(created.invoice!.id);
      expect(paid.isSuccess, isTrue);
      expect(paid.invoice!.status, InvoiceStatus.paid);

      // Sem InvoiceReversalService a reversão usa o InvoiceService.reverse
      // (fluxo puro, sem Financeiro).
      final reversed = await workflow.revert(created.invoice!.id);
      expect(reversed.isSuccess, isTrue);
      expect(reversed.invoice!.status, InvoiceStatus.reversed);
      expect(reversed.invoice!.reversedAt, isNotNull);
      expect(reversed.invoice!.paidAt, isNotNull);
    });

    test('blocks repeated and regressive transitions', () async {
      final created = await invoiceService.create(
        quoteId: 'quote-1',
        type: InvoiceType.service,
        items: const [
          InvoiceItemInput(
            description: 'Som',
            quantity: 1,
            unitPriceCents: 10000,
          ),
        ],
      );
      final issued = await workflow.issue(created.invoice!.id);
      expect(issued.isSuccess, isTrue);

      final again = await workflow.issue(created.invoice!.id);
      expect(again.isSuccess, isFalse);

      final regress = await workflow.advance(
        created.invoice!.id,
        InvoiceStatus.draft,
      );
      expect(regress.isSuccess, isFalse);
    });

    test('cancels from draft and blocks pay on cancelled', () async {
      final created = await invoiceService.create(
        quoteId: 'quote-1',
        type: InvoiceType.service,
        items: const [
          InvoiceItemInput(
            description: 'Som',
            quantity: 1,
            unitPriceCents: 10000,
          ),
        ],
      );
      final cancelled = await workflow.cancel(created.invoice!.id);
      expect(cancelled.isSuccess, isTrue);
      expect(cancelled.invoice!.status, InvoiceStatus.cancelled);

      final pay = await workflow.markPaid(created.invoice!.id);
      expect(pay.isSuccess, isFalse);
    });
  });
}
