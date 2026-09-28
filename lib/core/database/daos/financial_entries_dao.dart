part of '../app_database.dart';

@DriftAccessor(tables: [FinancialEntries])
class FinancialEntriesDao extends DatabaseAccessor<AppDatabase>
    with _$FinancialEntriesDaoMixin {
  FinancialEntriesDao(super.db);

  Future<List<FinancialEntryRow>> getAllOrdered() {
    return (select(
      financialEntries,
    )..orderBy([(row) => OrderingTerm.asc(row.date)])).get();
  }

  Future<FinancialEntryRow?> getById(String id) {
    return (select(
      financialEntries,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<FinancialEntryRow?> getByInvoiceId(String invoiceId) {
    return (select(
      financialEntries,
    )..where((row) => row.invoiceId.equals(invoiceId))).getSingleOrNull();
  }

  /// The single compensatory entry that reverses [reversesEntryId] (the
  /// original automatic revenue), or `null` when it has not been reversed
  /// yet. Enforced 1:1 by the unique index on `reverses_entry_id`.
  Future<FinancialEntryRow?> getByReversesEntryId(String reversesEntryId) {
    return (select(financialEntries)
          ..where((row) => row.reversesEntryId.equals(reversesEntryId)))
        .getSingleOrNull();
  }

  Future<List<FinancialEntryRow>> getAllByQuoteId(String quoteId) {
    return (select(financialEntries)
          ..where((row) => row.quoteId.equals(quoteId))
          ..orderBy([(row) => OrderingTerm.asc(row.date)]))
        .get();
  }

  Future<void> insertRow(FinancialEntriesCompanion row) {
    return into(financialEntries).insert(row);
  }

  Future<bool> updateRow(FinancialEntriesCompanion row) {
    return update(financialEntries).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      financialEntries,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
