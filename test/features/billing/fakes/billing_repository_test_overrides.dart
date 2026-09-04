import 'package:eventpro/features/billing/providers/billing_clock_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_item_repository_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_repository_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_service_provider.dart';
import 'package:eventpro/features/billing/providers/invoice_workflow_service_provider.dart';
import 'package:eventpro/features/billing/utils/invoice_workflow_service.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import 'fake_invoice_item_repository.dart';
import 'fake_invoice_repository.dart';

List<Override> billingRepositoryOverrides({
  FakeInvoiceRepository? invoiceRepository,
  FakeInvoiceItemRepository? itemRepository,
  FakeQuoteRepository? quoteRepository,
  DateTime Function()? clock,
}) {
  return [
    invoiceRepositoryProvider.overrideWithValue(
      invoiceRepository ?? FakeInvoiceRepository(),
    ),
    invoiceItemRepositoryProvider.overrideWithValue(
      itemRepository ?? FakeInvoiceItemRepository(),
    ),
    quoteRepositoryProvider.overrideWithValue(
      quoteRepository ?? FakeQuoteRepository(),
    ),
    // O fluxo de pagamento em testes de UI/providers de billing usa o
    // InvoiceWorkflowService LEGADO (sem integração Financeiro), isolando o
    // grafo de providers do appDatabaseProvider/Financeiro. A integração
    // automática de receita é coberta por testes dedicados do
    // InvoicePaidRevenueService.
    invoiceWorkflowServiceProvider.overrideWith(
      (ref) => InvoiceWorkflowService(
        invoiceService: ref.watch(invoiceServiceProvider),
        invoiceRepository: ref.watch(invoiceRepositoryProvider),
      ),
    ),
    if (clock != null) billingClockProvider.overrideWithValue(clock),
  ];
}
