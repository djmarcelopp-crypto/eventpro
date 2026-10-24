/// Kind of real financial event surfaced in "Últimas atividades".
///
/// Every value maps to a fact that already exists on a [FinancialEntry]; the
/// feed never invents activity rows.
enum FinancialActivityKind { registered, settled, reversed }

/// Presentation-only row for the financial activity feed.
class FinancialActivityItem {
  const FinancialActivityItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.occurredAt,
    required this.entryId,
  });

  final String id;
  final FinancialActivityKind kind;

  /// Short headline, e.g. "Lançamento quitado".
  final String title;

  /// Context line: the entry description plus its flow/status.
  final String subtitle;

  /// Timestamp of the fact that generated this row.
  final DateTime occurredAt;

  /// Entry this row derives from — used to open its detail.
  final String entryId;
}
