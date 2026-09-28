part of '../app_database.dart';

@DriftAccessor(tables: [InvoiceNumberSequences])
class InvoiceNumberSequencesDao extends DatabaseAccessor<AppDatabase>
    with _$InvoiceNumberSequencesDaoMixin {
  InvoiceNumberSequencesDao(super.db);

  /// Reads the current high-watermark (may be null when no number was ever
  /// reserved for [year]).
  Future<int?> lastSequenceFor(int year) async {
    final row = await (select(
      invoiceNumberSequences,
    )..where((sequence) => sequence.year.equals(year))).getSingleOrNull();
    return row?.lastSequence;
  }

  /// Atomically reserves and persists the next sequence for [year]
  /// (lastSequence + 1). Because the row is only ever advanced — never
  /// decremented or removed — a reserved number is burned even if the linked
  /// invoice is later deleted.
  Future<int> reserveNext(int year) async {
    return transaction(() async {
      final existing = await (select(
        invoiceNumberSequences,
      )..where((sequence) => sequence.year.equals(year))).getSingleOrNull();
      final next = (existing?.lastSequence ?? 0) + 1;

      await into(invoiceNumberSequences).insertOnConflictUpdate(
        InvoiceNumberSequencesCompanion.insert(
          year: Value(year),
          lastSequence: next,
        ),
      );

      return next;
    });
  }
}
