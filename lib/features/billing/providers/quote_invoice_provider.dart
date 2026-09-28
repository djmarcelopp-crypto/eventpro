import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/invoice.dart';
import '../models/invoice_item_input.dart';
import '../models/invoice_operation_result.dart';
import '../models/invoice_type.dart';
import '../models/quote_invoice_summary.dart';
import '../utils/quote_invoice_service.dart';
import 'invoice_provider.dart';
import 'quote_invoice_service_provider.dart';

class QuoteInvoiceNotifier extends AsyncNotifier<List<Invoice>> {
  QuoteInvoiceNotifier(this.quoteId);

  final String quoteId;

  QuoteInvoiceService get _service => ref.read(quoteInvoiceServiceProvider);

  @override
  Future<List<Invoice>> build() async {
    final summary = await _service.summaryForQuote(quoteId);
    return summary.invoices;
  }

  Future<InvoiceOperationResult> generate({
    required List<InvoiceItemInput> items,
    InvoiceType type = InvoiceType.service,
    String? invoiceNumber,
    int taxCents = 0,
    int discountCents = 0,
    String notes = '',
  }) async {
    final result = await _service.generateForQuote(
      quoteId: quoteId,
      items: items,
      type: type,
      invoiceNumber: invoiceNumber,
      taxCents: taxCents,
      discountCents: discountCents,
      notes: notes,
    );
    if (result.isSuccess && result.invoice != null) {
      final current = state.value ?? const <Invoice>[];
      state = AsyncValue.data(List.unmodifiable([result.invoice!, ...current]));
      ref.invalidate(invoiceProvider);
    }
    return result;
  }

  Future<InvoiceOperationResult> issue(String invoiceId) async {
    final result = await ref
        .read(invoiceProvider.notifier)
        .issueInvoice(invoiceId);
    if (result.isSuccess) {
      ref.invalidateSelf();
    }
    return result;
  }

  Future<InvoiceOperationResult> registerPayment(String invoiceId) async {
    final result = await ref.read(invoiceProvider.notifier).markPaid(invoiceId);
    if (result.isSuccess && result.invoice != null) {
      _replace(result.invoice!);
    }
    return result;
  }

  Future<InvoiceOperationResult> cancel(String invoiceId) async {
    final result = await ref
        .read(invoiceProvider.notifier)
        .cancelInvoice(invoiceId);
    if (result.isSuccess && result.invoice != null) {
      _replace(result.invoice!);
    }
    return result;
  }

  /// Reverts a `paid` invoice (estorno), delegating to the audited
  /// [InvoiceNotifier.revertPayment] flow: the original invoice, its payment
  /// record and the linked revenue are all preserved, and a compensating
  /// entry is posted to Financeiro in the same transaction.
  Future<InvoiceOperationResult> reverse(String invoiceId) async {
    final result = await ref
        .read(invoiceProvider.notifier)
        .revertPayment(invoiceId);
    if (result.isSuccess && result.invoice != null) {
      _replace(result.invoice!);
    }
    return result;
  }

  /// Deletes an invoice that carries no financial footprint (`draft`,
  /// `issued` or `cancelled` — never `paid`/`reversed`, which the domain
  /// refuses so that payment + estorno history survives).
  ///
  /// Delegates to [InvoiceNotifier.deleteInvoice], which burns the
  /// `INV-ANO-####` number idempotently and already invalidates this
  /// quote-scoped provider; the local list is trimmed so the card disappears
  /// without waiting for the rebuild.
  Future<InvoiceOperationResult> delete(String invoiceId) async {
    final result = await ref
        .read(invoiceProvider.notifier)
        .deleteInvoice(invoiceId);
    if (result.isSuccess && result.invoice != null) {
      final removed = result.invoice!;
      final current = state.value ?? const <Invoice>[];
      state = AsyncValue.data(
        List.unmodifiable([
          for (final item in current)
            if (item.id != removed.id) item,
        ]),
      );
    }
    return result;
  }

  void _replace(Invoice invoice) {
    final current = state.value ?? const <Invoice>[];
    state = AsyncValue.data(
      List.unmodifiable([
        for (final item in current)
          if (item.id == invoice.id) invoice else item,
      ]),
    );
  }
}

/// Quote-scoped invoice list.
///
/// `.autoDispose`: when the user leaves a quote's "Faturamentos do orçamento",
/// the provider is discarded. On the next entry `build()` re-runs against the
/// database, so an invoice created elsewhere (e.g. global "Novo faturamento")
/// is visible immediately after reopening — no stale empty list is kept while
/// the app session lives.
final quoteInvoiceProvider = AsyncNotifierProvider.family
    .autoDispose<QuoteInvoiceNotifier, List<Invoice>, String>(
      QuoteInvoiceNotifier.new,
    );

final quoteInvoiceSummaryProvider = Provider.family
    .autoDispose<AsyncValue<QuoteInvoiceSummary>, String>((ref, quoteId) {
      return ref
          .watch(quoteInvoiceProvider(quoteId))
          .whenData(
            (invoices) =>
                QuoteInvoiceSummary(quoteId: quoteId, invoices: invoices),
          );
    });
