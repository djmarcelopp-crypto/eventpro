import 'financial_entry_status.dart';
import 'financial_flow_kind.dart';

/// A single financial movement: a revenue (receita) or an expense (despesa).
///
/// Both concepts are represented by this single entity, discriminated by
/// [kind], instead of two near-identical classes. This follows the same
/// discriminator pattern already used elsewhere in the project (e.g.
/// `QuoteStatus`, `AgendaOccupancyKind`) and avoids duplicating fields that
/// would otherwise be identical between a "Revenue" and an "Expense" class.
class FinancialEntry {
  const FinancialEntry({
    required this.id,
    required this.kind,
    required this.description,
    required this.amountCents,
    required this.date,
    required this.categoryId,
    required this.createdAt,
    required this.updatedAt,
    this.status = FinancialEntryStatus.pending,
    this.paidAt,
    this.notes,
    this.quoteId,
    this.invoiceId,
    this.reversesEntryId,
  });

  final String id;
  final FinancialFlowKind kind;
  final String description;

  /// Monetary amount in cents, always positive. The sign of the movement is
  /// determined by [kind], not by this value.
  final int amountCents;

  /// Civil date (competência) the entry refers to, e.g. when the revenue was
  /// earned or the expense was incurred.
  final DateTime date;
  final String categoryId;
  final FinancialEntryStatus status;

  /// When the entry was actually settled (received or paid). Only meaningful
  /// when [status] is [FinancialEntryStatus.paid].
  final DateTime? paidAt;
  final String? notes;

  /// Optional reference to the event/quote this entry belongs to. Points to
  /// `Quote.id` — the single source of truth for events — so no event data
  /// (client, date, venue, etc.) is duplicated here. `null` means this entry
  /// is not tied to any specific event (e.g. general company overhead).
  final String? quoteId;

  /// Optional direct link to the [Invoice] that originated this entry through
  /// the automatic Faturamento → Financeiro integration (invoice marked paid
  /// → income entry). `null` means this is a manual entry not backed by an
  /// invoice. Paired with [quoteId]: the quote keeps event aggregation while
  /// `invoiceId` gives 1:1 invoice ↔ entry traceability (1 paid invoice = 1
  /// automatic revenue).
  final String? invoiceId;

  /// Optional link to the original automatic revenue entry that this entry
  /// reverses (invoice estorno). The original entry is never deleted nor
  /// altered — the reversal is a compensatory `expense` entry pointing back
  /// to it via this field, so the full audit trail (original revenue → its
  /// estorno) survives. `null` means this is not a reversal entry. The
  /// reversed invoice is reached transitively: this entry does NOT reuse
  /// [invoiceId] (the 1:1 automatic-revenue unique index would be violated).
  final String? reversesEntryId;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isIncome => kind == FinancialFlowKind.income;
  bool get isExpense => kind == FinancialFlowKind.expense;
  bool get isPaid => status == FinancialEntryStatus.paid;

  /// True when this entry is the compensatory reversal of another entry.
  bool get isReversal => reversesEntryId != null;

  FinancialEntry copyWith({
    String? id,
    FinancialFlowKind? kind,
    String? description,
    int? amountCents,
    DateTime? date,
    String? categoryId,
    FinancialEntryStatus? status,
    DateTime? paidAt,
    String? notes,
    String? quoteId,
    String? invoiceId,
    String? reversesEntryId,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearPaidAt = false,
    bool clearNotes = false,
    bool clearQuoteId = false,
    bool clearInvoiceId = false,
    bool clearReversesEntryId = false,
  }) {
    return FinancialEntry(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      description: description ?? this.description,
      amountCents: amountCents ?? this.amountCents,
      date: date ?? this.date,
      categoryId: categoryId ?? this.categoryId,
      status: status ?? this.status,
      paidAt: clearPaidAt ? null : (paidAt ?? this.paidAt),
      notes: clearNotes ? null : (notes ?? this.notes),
      quoteId: clearQuoteId ? null : (quoteId ?? this.quoteId),
      invoiceId: clearInvoiceId ? null : (invoiceId ?? this.invoiceId),
      reversesEntryId: clearReversesEntryId
          ? null
          : (reversesEntryId ?? this.reversesEntryId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
