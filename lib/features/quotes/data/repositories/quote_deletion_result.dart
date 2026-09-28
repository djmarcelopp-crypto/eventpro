/// Outcome of `QuoteRepository.delete`.
///
/// D0 — physical deletion is only allowed while the quote has no business
/// dependencies that would become orphaned. The persistence layer enforces
/// `RESTRICT` on `contracts`, `invoices` and `operational_lots` (a raw delete
/// would fail with a foreign-key error), and `financial_entries` is `SET NULL`
/// — a business decision documented in D0 forbids leaving financial entries
/// without their quote context, so they block deletion too.
enum QuoteDeletionStatus { deleted, blocked, notFound }

/// Dependency that prevents a physical delete.
enum QuoteDeletionBlockReason {
  contracts,
  invoices,
  operationalLots,
  financialEntries,
}

class QuoteDeletionResult {
  const QuoteDeletionResult({
    required this.status,
    this.blockReasons = const [],
  });

  final QuoteDeletionStatus status;
  final List<QuoteDeletionBlockReason> blockReasons;

  bool get isDeleted => status == QuoteDeletionStatus.deleted;
}
