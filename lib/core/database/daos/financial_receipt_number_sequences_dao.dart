part of '../app_database.dart';

@DriftAccessor(tables: [FinancialReceiptNumberSequences])
class FinancialReceiptNumberSequencesDao
    extends DatabaseAccessor<AppDatabase>
    with _$FinancialReceiptNumberSequencesDaoMixin {
  FinancialReceiptNumberSequencesDao(super.db);

  /// Current high-watermark for [year], or `null` when no number was ever
  /// reserved for that year.
  Future<int?> lastSequenceFor(int year) async {
    final row = await (select(financialReceiptNumberSequences)
          ..where((sequence) => sequence.year.equals(year)))
        .getSingleOrNull();
    return row?.lastSequence;
  }

  /// Atomically reserves and persists the next sequence for [year]. The row
  /// only ever advances — a reserved number is burned even if the receipt is
  /// later cancelled, so a number is never reused.
  Future<int> reserveNext(int year) async {
    return transaction(() async {
      final existing = await (select(financialReceiptNumberSequences)
            ..where((sequence) => sequence.year.equals(year)))
          .getSingleOrNull();
      final next = (existing?.lastSequence ?? 0) + 1;

      await into(financialReceiptNumberSequences).insertOnConflictUpdate(
        FinancialReceiptNumberSequencesCompanion.insert(
          year: Value(year),
          lastSequence: next,
        ),
      );

      return next;
    });
  }
}
