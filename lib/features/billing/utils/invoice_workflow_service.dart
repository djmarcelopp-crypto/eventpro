import '../data/repositories/invoice_repository.dart';
import '../models/invoice.dart';
import '../models/invoice_operation_result.dart';
import '../models/invoice_status.dart';
import '../models/invoice_workflow_summary.dart';
import 'invoice_paid_revenue_service.dart';
import 'invoice_reversal_service.dart';
import 'invoice_service.dart';
import 'invoice_status_transitions.dart';

/// Coordinates invoice status workflow for UI and callers.
///
/// **Does not own a transition matrix.** All transition checks delegate to
/// [InvoiceStatusTransitions]. Persistence is delegated to [InvoiceService].
///
/// When [paidRevenueService] is provided, the `paid` transition is delegated
/// to it so the automatic Faturamento → Financeiro revenue is created in the
/// same database transaction. When [reversalService] is provided, the
/// `reversed` transition is delegated to it so the auditable estorno
/// (compensatory financial entry) is created in the same database
/// transaction. When either is absent (legacy/direct tests), the plain
/// [InvoiceService] behavior is preserved.
///
/// No fiscal emission, PDF, boleto, PIX or bank integrations.
class InvoiceWorkflowService {
  InvoiceWorkflowService({
    required InvoiceService invoiceService,
    required InvoiceRepository invoiceRepository,
    InvoicePaidRevenueService? paidRevenueService,
    InvoiceReversalService? reversalService,
  }) : _invoiceService = invoiceService,
       _invoiceRepository = invoiceRepository,
       _paidRevenueService = paidRevenueService,
       _reversalService = reversalService;

  final InvoiceService _invoiceService;
  final InvoiceRepository _invoiceRepository;
  final InvoicePaidRevenueService? _paidRevenueService;
  final InvoiceReversalService? _reversalService;

  bool canTransition(InvoiceStatus from, InvoiceStatus to) {
    return InvoiceStatusTransitions.canTransition(from, to);
  }

  bool wouldRegress(InvoiceStatus from, InvoiceStatus to) {
    return InvoiceStatusTransitions.wouldRegress(from, to);
  }

  InvoiceWorkflowSummary summarize(Invoice invoice) {
    final allowed = <InvoiceStatus>{
      for (final candidate in InvoiceStatus.values)
        if (canTransition(invoice.status, candidate)) candidate,
    };

    final canIssue = allowed.contains(InvoiceStatus.issued);
    final canMarkPaid = allowed.contains(InvoiceStatus.paid);
    final canCancel = allowed.contains(InvoiceStatus.cancelled);
    final canReverse = allowed.contains(InvoiceStatus.reversed);
    final isFinal =
        invoice.status == InvoiceStatus.paid && !canReverse ||
        invoice.status == InvoiceStatus.cancelled ||
        invoice.status == InvoiceStatus.reversed;
    // Edit / delete are NOT status transitions: they are decided directly by
    // the lifecycle policy. The rule is "financial impact", not the status
    // label: the automatic revenue is created exactly once, when the invoice
    // becomes `paid`, so `draft` and `issued` have no financial footprint yet
    // and their content may still be corrected. From `paid` onward the
    // document is immutable — it must be reversed (estorno), never edited nor
    // erased. `reversed` is likewise never deletable: it carries a payment
    // plus its compensatory entry and must survive for audit.
    final canEdit =
        invoice.status == InvoiceStatus.draft ||
        invoice.status == InvoiceStatus.issued;
    final canDelete =
        invoice.status != InvoiceStatus.paid &&
        invoice.status != InvoiceStatus.reversed;

    final nextStatus = _preferredNextStatus(invoice.status, allowed);
    final blockReason = _blockReason(
      status: invoice.status,
      canIssue: canIssue,
      canMarkPaid: canMarkPaid,
      canCancel: canCancel,
      canReverse: canReverse,
      canEdit: canEdit,
      canDelete: canDelete,
      isFinal: isFinal,
    );

    return InvoiceWorkflowSummary(
      invoice: invoice,
      allowedNextStatuses: Set.unmodifiable(allowed),
      canIssue: canIssue,
      canMarkPaid: canMarkPaid,
      canCancel: canCancel,
      canReverse: canReverse,
      canEdit: canEdit,
      canDelete: canDelete,
      isFinal: isFinal,
      nextStatus: nextStatus,
      blockReason: blockReason,
    );
  }

  Future<InvoiceWorkflowSummary?> summarizeById(String id) async {
    final invoice = await _invoiceRepository.findById(id);
    if (invoice == null) return null;
    return summarize(invoice);
  }

  Future<InvoiceOperationResult> advance(String id, InvoiceStatus to) async {
    final existing = await _invoiceRepository.findById(id);
    if (existing == null) {
      return InvoiceOperationResult.notFound();
    }

    if (existing.status == to) {
      return InvoiceOperationResult.invalidTransition();
    }

    if (wouldRegress(existing.status, to)) {
      return InvoiceOperationResult.invalidTransition();
    }

    if (!canTransition(existing.status, to)) {
      if (to == InvoiceStatus.paid &&
          existing.status == InvoiceStatus.cancelled) {
        return InvoiceOperationResult.cannotPayCancelled();
      }
      if (to == InvoiceStatus.cancelled &&
          existing.status == InvoiceStatus.paid) {
        return InvoiceOperationResult.cannotCancelPaid();
      }
      return InvoiceOperationResult.invalidTransition();
    }

    return switch (to) {
      InvoiceStatus.issued => _invoiceService.issue(id),
      InvoiceStatus.paid =>
        (_paidRevenueService?.pay(id) ?? _invoiceService.markPaid(id)),
      InvoiceStatus.cancelled => _invoiceService.cancel(id),
      InvoiceStatus.reversed =>
        (_reversalService?.reverse(id) ?? _invoiceService.reverse(id)),
      InvoiceStatus.draft => InvoiceOperationResult.invalidTransition(),
    };
  }

  Future<InvoiceOperationResult> issue(String id) =>
      advance(id, InvoiceStatus.issued);

  Future<InvoiceOperationResult> markPaid(String id) =>
      advance(id, InvoiceStatus.paid);

  Future<InvoiceOperationResult> cancel(String id) =>
      advance(id, InvoiceStatus.cancelled);

  /// Audited estorno: delegates to [InvoiceReversalService] when wired so the
  /// compensatory financial entry and the `paid → reversed` transition commit
  /// atomically; otherwise falls back to the plain [InvoiceService.reverse].
  Future<InvoiceOperationResult> revert(String id) =>
      advance(id, InvoiceStatus.reversed);

  InvoiceStatus? _preferredNextStatus(
    InvoiceStatus current,
    Set<InvoiceStatus> allowed,
  ) {
    final forward =
        InvoiceStatusTransitions.forwardTransitions[current] ?? const {};
    for (final candidate in forward) {
      if (allowed.contains(candidate)) return candidate;
    }
    return null;
  }

  String? _blockReason({
    required InvoiceStatus status,
    required bool canIssue,
    required bool canMarkPaid,
    required bool canCancel,
    required bool canReverse,
    required bool canEdit,
    required bool canDelete,
    required bool isFinal,
  }) {
    if (status == InvoiceStatus.paid) {
      // Estorno é a ação primária do happy-path de uma invoice paga.
      return canReverse ? null : 'Faturamento já está pago';
    }
    if (status == InvoiceStatus.cancelled) {
      return 'Faturamento cancelado';
    }
    if (status == InvoiceStatus.reversed) {
      return 'Faturamento estornado';
    }
    if (status == InvoiceStatus.draft && !canMarkPaid) {
      return 'Emissão necessária antes do pagamento';
    }
    if (status == InvoiceStatus.issued && !canIssue && canMarkPaid) {
      return null;
    }
    if (!canIssue && !canMarkPaid && !canCancel && !canReverse && isFinal) {
      return 'Estado final — nenhuma transição disponível';
    }
    return null;
  }
}
