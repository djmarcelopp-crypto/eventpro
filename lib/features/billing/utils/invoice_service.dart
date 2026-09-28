import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/invoice_item_repository.dart';
import '../data/repositories/invoice_repository.dart';
import '../models/invoice.dart';
import '../models/invoice_item.dart';
import '../models/invoice_item_input.dart';
import '../models/invoice_operation_result.dart';
import '../models/invoice_status.dart';
import '../models/invoice_type.dart';
import 'invoice_item_validator.dart';
import 'invoice_status_transitions.dart';
import 'invoice_totals.dart';
import 'invoice_validator.dart';

/// Coordinates invoice lifecycle, numbering and totals.
///
/// **Numbering:** [invoiceNumber] may be omitted by the caller; when omitted
/// (null/blank), an `INV-YYYY-####` is reserved from a durable, per-year
/// high-watermark ([InvoiceRepository.reserveNextNumber]) so a number is
/// never reused after its invoice is deleted. When provided, the trimmed
/// value is required and must be unique (case-insensitive).
///
/// **Totals:** always recomputed from items + tax/discount — never trusted
/// from the caller. [InvoiceStatusTransitions] is the sole status matrix.
///
/// **Consistency:** items are validated before any write; if item persistence
/// fails after the invoice insert, the invoice is deleted (CASCADE removes
/// any partial items).
///
/// No fiscal emission, PDF generation or bank integrations.
class InvoiceService {
  InvoiceService({
    required InvoiceRepository invoiceRepository,
    required InvoiceItemRepository itemRepository,
    required QuoteRepository quoteRepository,
    DateTime Function()? clock,
  }) : _invoiceRepository = invoiceRepository,
       _itemRepository = itemRepository,
       _quoteRepository = quoteRepository,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final InvoiceRepository _invoiceRepository;
  final InvoiceItemRepository _itemRepository;
  final QuoteRepository _quoteRepository;
  final DateTime Function() _clock;

  Future<InvoiceOperationResult> create({
    required String quoteId,
    required InvoiceType type,
    required List<InvoiceItemInput> items,
    String? invoiceNumber,
    int taxCents = 0,
    int discountCents = 0,
    String notes = '',
    DateTime? dueDate,
  }) async {
    final quote = await _quoteRepository.findById(quoteId);
    if (quote == null) {
      return InvoiceOperationResult.quoteNotFound();
    }

    final resolvedNumber = await _resolveInvoiceNumber(invoiceNumber);
    if (resolvedNumber == null) {
      return InvoiceOperationResult.validationFailed([
        InvoiceValidator.invoiceNumberRequiredError,
      ]);
    }

    final itemErrors = _validateItemInputs(items);
    if (itemErrors != null) {
      return InvoiceOperationResult.validationFailed(itemErrors);
    }

    final totalsError = _validateTotals(
      items: items,
      taxCents: taxCents,
      discountCents: discountCents,
    );
    if (totalsError != null) {
      return InvoiceOperationResult.validationFailed(totalsError);
    }

    final subtotal = InvoiceTotals.subtotalFromInputs(items);
    final total = InvoiceTotals.totalCents(
      subtotalCents: subtotal,
      taxCents: taxCents,
      discountCents: discountCents,
    );

    final fieldsResult = InvoiceValidator.validateFields(
      quoteId: quoteId,
      invoiceNumber: resolvedNumber,
      type: type,
      status: InvoiceStatus.draft,
      subtotalCents: subtotal,
      taxCents: taxCents,
      discountCents: discountCents,
      totalCents: total,
    );
    if (!fieldsResult.isValid) {
      return InvoiceOperationResult.validationFailed(fieldsResult.errors);
    }

    if (await _hasDuplicateNumber(resolvedNumber)) {
      return InvoiceOperationResult.duplicateNumber();
    }

    final now = _clock();
    final invoiceId = _uuid.v7();
    final invoice = Invoice(
      id: invoiceId,
      quoteId: quoteId,
      invoiceNumber: resolvedNumber,
      type: type,
      status: InvoiceStatus.draft,
      dueDate: dueDate,
      subtotalCents: subtotal,
      taxCents: taxCents,
      discountCents: discountCents,
      totalCents: total,
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _invoiceRepository.insert(invoice);
    } catch (_) {
      return InvoiceOperationResult.failure();
    }

    try {
      for (final input in items) {
        final lineTotal = InvoiceTotals.lineTotalCents(
          quantity: input.quantity,
          unitPriceCents: input.unitPriceCents,
        );
        final item = InvoiceItem(
          id: _uuid.v7(),
          invoiceId: invoiceId,
          description: input.description.trim(),
          quantity: input.quantity,
          unitPriceCents: input.unitPriceCents,
          totalPriceCents: lineTotal,
        );
        await _itemRepository.insert(item);
      }
      return InvoiceOperationResult.success(invoice);
    } catch (_) {
      // Compensate: CASCADE on invoice_items removes any partial lines.
      try {
        await _invoiceRepository.delete(invoiceId);
      } catch (_) {
        // Best-effort cleanup; surface the original failure.
      }
      return InvoiceOperationResult.failure();
    }
  }

  Future<InvoiceOperationResult> issue(String id) {
    return _transition(
      id: id,
      to: InvoiceStatus.issued,
      apply: (existing, now) => existing.copyWith(
        status: InvoiceStatus.issued,
        issueDate: now,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  Future<InvoiceOperationResult> markPaid(String id) {
    return _transition(
      id: id,
      to: InvoiceStatus.paid,
      apply: (existing, now) => existing.copyWith(
        status: InvoiceStatus.paid,
        paidAt: now,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  Future<InvoiceOperationResult> cancel(String id) {
    return _transition(
      id: id,
      to: InvoiceStatus.cancelled,
      apply: (existing, now) => existing.copyWith(
        status: InvoiceStatus.cancelled,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Pure `paid → reversed` transition, without any Financeiro side effect.
  ///
  /// This mirrors [cancel] and exists for callers that deliberately do **not**
  /// run the automatic Faturamento → Financeiro integration (legacy billing
  /// paths/tests). The audited production path is
  /// [InvoiceReversalService] — [InvoiceWorkflowService.revert] delegates
  /// here only when no reversal service is wired.
  Future<InvoiceOperationResult> reverse(String id) {
    return _transition(
      id: id,
      to: InvoiceStatus.reversed,
      apply: (existing, now) => existing.copyWith(
        status: InvoiceStatus.reversed,
        reversedAt: now,
        updatedAt: now,
        createdAt: existing.createdAt,
      ),
    );
  }

  /// Replaces the content of an editable invoice (type, items, taxes,
  /// discount, notes, due date). The invoice number, quote link and createdAt
  /// are preserved.
  ///
  /// Editable states are `draft` and `issued`: neither has produced the
  /// automatic financial revenue yet (that happens only on `paid`), so
  /// correcting them cannot break Financeiro. From `paid` onward the document
  /// is immutable — [InvoiceReversalService] is the audited way to undo it.
  ///
  /// Items are rewritten (delete + re-insert) so multi-line drafts stay
  /// consistent; totals are recomputed from items — never trusted from caller.
  Future<InvoiceOperationResult> update({
    required String id,
    InvoiceType? type,
    List<InvoiceItemInput>? items,
    DateTime? dueDate,
    bool clearDueDate = false,
    int? taxCents,
    int? discountCents,
    String? notes,
  }) async {
    final existing = await _invoiceRepository.findById(id);
    if (existing == null) {
      return InvoiceOperationResult.notFound();
    }
    if (existing.status != InvoiceStatus.draft &&
        existing.status != InvoiceStatus.issued) {
      return InvoiceOperationResult.cannotEditNonDraft();
    }

    final nextItems = items ?? const <InvoiceItemInput>[];
    final nextTax = taxCents ?? existing.taxCents;
    final nextDiscount = discountCents ?? existing.discountCents;

    if (nextItems.isEmpty) {
      return InvoiceOperationResult.validationFailed(const [
        'Informe ao menos um item da fatura',
      ]);
    }
    final itemErrors = _validateItemInputs(nextItems);
    if (itemErrors != null) {
      return InvoiceOperationResult.validationFailed(itemErrors);
    }
    final totalsError = _validateTotals(
      items: nextItems,
      taxCents: nextTax,
      discountCents: nextDiscount,
    );
    if (totalsError != null) {
      return InvoiceOperationResult.validationFailed(totalsError);
    }

    final subtotal = InvoiceTotals.subtotalFromInputs(nextItems);
    final total = InvoiceTotals.totalCents(
      subtotalCents: subtotal,
      taxCents: nextTax,
      discountCents: nextDiscount,
    );

    final now = _clock();
    final updated = existing.copyWith(
      type: type ?? existing.type,
      // `clearDueDate` must be forwarded explicitly: passing `dueDate: null`
      // alone is indistinguishable from "not informed" and would silently keep
      // the previous date.
      dueDate: dueDate,
      clearDueDate: clearDueDate,
      taxCents: nextTax,
      discountCents: nextDiscount,
      subtotalCents: subtotal,
      totalCents: total,
      notes: (notes ?? existing.notes).trim(),
      updatedAt: now,
    );

    try {
      if (nextItems.isNotEmpty) {
        await _itemRepository.deleteByInvoiceId(id);
        for (final input in nextItems) {
          final lineTotal = InvoiceTotals.lineTotalCents(
            quantity: input.quantity,
            unitPriceCents: input.unitPriceCents,
          );
          final item = InvoiceItem(
            id: _uuid.v7(),
            invoiceId: id,
            description: input.description.trim(),
            quantity: input.quantity,
            unitPriceCents: input.unitPriceCents,
            totalPriceCents: lineTotal,
          );
          await _itemRepository.insert(item);
        }
      }
      await _invoiceRepository.update(updated);
      return InvoiceOperationResult.success(updated);
    } catch (_) {
      return InvoiceOperationResult.failure();
    }
  }

  /// Deletes an invoice that has no irreversible financial effect.
  ///
  /// Allowed states: `draft`, `issued` (never paid) and `cancelled` (never
  /// paid). A `paid` invoice is never deletable. A `reversed` invoice is also
  /// never deletable — its history (payment + estorno) must be preserved for
  /// audit. Deletion removes the invoice row and, via CASCADE on
  /// `invoice_items`, its line items.
  Future<InvoiceOperationResult> delete(String id) async {
    final existing = await _invoiceRepository.findById(id);
    if (existing == null) {
      return InvoiceOperationResult.notFound();
    }
    if (existing.status == InvoiceStatus.paid) {
      return InvoiceOperationResult.cannotDeletePaid();
    }
    if (existing.status == InvoiceStatus.reversed) {
      return InvoiceOperationResult.cannotDeleteReversed();
    }
    try {
      await _invoiceRepository.delete(id);
      return InvoiceOperationResult.success(existing);
    } catch (_) {
      return InvoiceOperationResult.failure();
    }
  }

  Future<Invoice?> findById(String id) => _invoiceRepository.findById(id);

  Future<List<Invoice>> listByQuoteId(String quoteId) =>
      _invoiceRepository.listByQuoteId(quoteId);

  Future<List<InvoiceItem>> listItems(String invoiceId) =>
      _itemRepository.listByInvoiceId(invoiceId);

  Future<InvoiceOperationResult> _transition({
    required String id,
    required InvoiceStatus to,
    required Invoice Function(Invoice existing, DateTime now) apply,
  }) async {
    final existing = await _invoiceRepository.findById(id);
    if (existing == null) {
      return InvoiceOperationResult.notFound();
    }

    if (InvoiceStatusTransitions.wouldRegress(existing.status, to)) {
      return InvoiceOperationResult.invalidTransition();
    }

    if (!InvoiceStatusTransitions.canTransition(existing.status, to)) {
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

    final now = _clock();
    final updated = apply(existing, now);

    try {
      await _invoiceRepository.update(updated);
      return InvoiceOperationResult.success(updated);
    } catch (_) {
      return InvoiceOperationResult.failure();
    }
  }

  /// Resolves caller input: omit/blank → auto `INV-YYYY-####`; else trimmed.
  /// Returns null only if a non-null input trims to empty after an unexpected
  /// path — blank/null always auto-generates.
  Future<String?> _resolveInvoiceNumber(String? invoiceNumber) async {
    final trimmed = invoiceNumber?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _nextInvoiceNumber();
    }
    return trimmed;
  }

  List<String>? _validateItemInputs(List<InvoiceItemInput> items) {
    if (items.isEmpty) {
      return const ['Informe ao menos um item da fatura'];
    }
    final errors = <String>[];
    for (final input in items) {
      final lineTotal = InvoiceTotals.lineTotalCents(
        quantity: input.quantity,
        unitPriceCents: input.unitPriceCents,
      );
      final result = InvoiceItemValidator.validateFields(
        invoiceId: 'pending',
        description: input.description,
        quantity: input.quantity,
        unitPriceCents: input.unitPriceCents,
        totalPriceCents: lineTotal,
      );
      errors.addAll(result.errors);
    }
    if (errors.isEmpty) return null;
    return List.unmodifiable(errors.toSet().toList());
  }

  List<String>? _validateTotals({
    required List<InvoiceItemInput> items,
    required int taxCents,
    required int discountCents,
  }) {
    if (taxCents < 0) {
      return [InvoiceValidator.taxNegativeError];
    }
    if (discountCents < 0) {
      return [InvoiceValidator.discountNegativeError];
    }
    final subtotal = InvoiceTotals.subtotalFromInputs(items);
    final total = InvoiceTotals.totalCents(
      subtotalCents: subtotal,
      taxCents: taxCents,
      discountCents: discountCents,
    );
    if (total < 0) {
      return [InvoiceValidator.totalNegativeError];
    }
    return null;
  }

  /// Reserves the next monotonic sequence for the current year and formats it
  /// as `INV-YYYY-####`. Delegates to [InvoiceRepository.reserveNextNumber], a
  /// durable high-watermark that never regresses after deletion — so a number
  /// is never reused.
  Future<String> _nextInvoiceNumber() async {
    final now = _clock();
    final sequence = await _invoiceRepository.reserveNextNumber(now.year);
    final padded = sequence.toString().padLeft(4, '0');
    return 'INV-${now.year}-$padded';
  }

  Future<bool> _hasDuplicateNumber(String number, {String? excludingId}) async {
    final all = await _invoiceRepository.listAll();
    final needle = number.trim().toLowerCase();
    return all.any(
      (invoice) =>
          invoice.id != excludingId &&
          invoice.invoiceNumber.trim().toLowerCase() == needle,
    );
  }
}
