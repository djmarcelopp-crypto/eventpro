import 'package:eventpro/features/financial/providers/financial_entries_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/invoice_repository.dart';
import '../models/invoice.dart';
import '../models/invoice_item.dart';
import '../models/invoice_item_input.dart';
import '../models/invoice_operation_result.dart';
import '../models/invoice_type.dart';
import '../utils/invoice_service.dart';
import '../utils/invoice_workflow_service.dart';
import 'invoice_financial_summary_provider.dart';
import 'invoice_repository_provider.dart';
import 'invoice_service_provider.dart';
import 'invoice_workflow_service_provider.dart';
import 'quote_invoice_provider.dart';

class InvoiceNotifier extends AsyncNotifier<List<Invoice>> {
  InvoiceRepository get _repository => ref.read(invoiceRepositoryProvider);
  InvoiceService get _service => ref.read(invoiceServiceProvider);
  InvoiceWorkflowService get _workflow =>
      ref.read(invoiceWorkflowServiceProvider);

  @override
  Future<List<Invoice>> build() async => _repository.listAll();

  Invoice? findById(String id) {
    final current = state.value;
    if (current == null) return null;
    for (final invoice in current) {
      if (invoice.id == id) return invoice;
    }
    return null;
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repository.listAll);
  }

  Future<InvoiceOperationResult> createInvoice({
    required String quoteId,
    required InvoiceType type,
    required List<InvoiceItemInput> items,
    String? invoiceNumber,
    int taxCents = 0,
    int discountCents = 0,
    String notes = '',
  }) async {
    final result = await _service.create(
      quoteId: quoteId,
      type: type,
      items: items,
      invoiceNumber: invoiceNumber,
      taxCents: taxCents,
      discountCents: discountCents,
      notes: notes,
    );
    if (result.isSuccess && result.invoice != null) {
      await _upsert(result.invoice!);
    }
    return result;
  }

  Future<InvoiceOperationResult> issueInvoice(String id) async {
    final result = await _workflow.issue(id);
    if (result.isSuccess && result.invoice != null) {
      await _upsert(result.invoice!);
    }
    return result;
  }

  Future<InvoiceOperationResult> markPaid(String id) async {
    final result = await _workflow.markPaid(id);
    if (result.isSuccess && result.invoice != null) {
      await _upsert(result.invoice!);
      // A receita automática da fatura paga foi criada no Financeiro pelo
      // InvoicePaidRevenueService — invalida a lista de lançamentos para que
      // o módulo Financeiro reflita o novo lançamento imediatamente.
      ref.invalidate(financialEntriesProvider);
    }
    return result;
  }

  Future<InvoiceOperationResult> revertPayment(String id) async {
    final result = await _workflow.revert(id);
    if (result.isSuccess && result.invoice != null) {
      await _upsert(result.invoice!);
      // O InvoiceReversalService postou o lançamento compensatório no
      // Financeiro na mesma transação — invalida a lista de lançamentos para
      // que o módulo Financeiro reflita a reversão imediatamente.
      ref.invalidate(financialEntriesProvider);
    }
    return result;
  }

  Future<InvoiceOperationResult> cancelInvoice(String id) async {
    final result = await _workflow.cancel(id);
    if (result.isSuccess && result.invoice != null) {
      await _upsert(result.invoice!);
    }
    return result;
  }

  Future<InvoiceOperationResult> editInvoice({
    required String id,
    InvoiceType? type,
    List<InvoiceItemInput>? items,
    DateTime? dueDate,
    bool clearDueDate = false,
    int? taxCents,
    int? discountCents,
    String? notes,
  }) async {
    final result = await _service.update(
      id: id,
      type: type,
      items: items,
      dueDate: dueDate,
      clearDueDate: clearDueDate,
      taxCents: taxCents,
      discountCents: discountCents,
      notes: notes,
    );
    if (result.isSuccess && result.invoice != null) {
      await _upsert(result.invoice!);
    }
    return result;
  }

  Future<InvoiceOperationResult> deleteInvoice(String id) async {
    final result = await _service.delete(id);
    if (result.isSuccess && result.invoice != null) {
      final removed = result.invoice!;

      // O número INV-ANO-#### é queimado no banco de forma idempotente
      // (tabela `invoice_number_sequences`) pela chamada a `_service.delete`.
      // Atualiza a lista global e notifica as visões do orçamento vinculado.
      await _remove(removed.id);
      _notifyQuote(removed.quoteId);
    }
    return result;
  }

  Future<List<InvoiceItem>> loadItems(String invoiceId) {
    return _service.listItems(invoiceId);
  }

  Future<void> _upsert(Invoice invoice) async {
    final current = state.value ?? const <Invoice>[];
    final exists = current.any((item) => item.id == invoice.id);
    final next = exists
        ? [
            for (final item in current)
              if (item.id == invoice.id) invoice else item,
          ]
        : [invoice, ...current];
    next.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = AsyncValue.data(List.unmodifiable(next));

    // Produto: qualquer criação/edição/emissão/pagamento/cancelamento de
    // faturamento deve refletir IMEDIATAMENTE nas telas relacionadas àquele
    // orçamento. Invalidamos a lista quote-escopada e os agregados financeiros
    // do orçamento — independente da origem da gravação (lista global, tela do
    // orçamento ou detalhe). Se a tela do quote está aberta (autoDispose vivo),
    // ela reconsulta o banco na mesma sessão; do contrário o invalidate é no-op.
    _notifyQuote(invoice.quoteId);
  }

  /// Reavalia as visões quote-escopadas de [quoteId] após uma escrita local.
  void _notifyQuote(String quoteId) {
    final trimmed = quoteId.trim();
    if (trimmed.isEmpty) return;
    ref.invalidate(quoteInvoiceProvider(trimmed));
    ref.invalidate(invoiceFinancialSummaryProvider(trimmed));
  }

  Future<void> _remove(String invoiceId) async {
    final current = state.value ?? const <Invoice>[];
    final next = current
        .where((invoice) => invoice.id != invoiceId)
        .toList(growable: false);
    state = AsyncValue.data(List.unmodifiable(next));
  }
}

final invoiceProvider = AsyncNotifierProvider<InvoiceNotifier, List<Invoice>>(
  InvoiceNotifier.new,
);
