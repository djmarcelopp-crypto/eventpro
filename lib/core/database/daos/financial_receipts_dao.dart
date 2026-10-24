part of '../app_database.dart';

@DriftAccessor(tables: [FinancialReceipts, FinancialReceiptIssues])
class FinancialReceiptsDao extends DatabaseAccessor<AppDatabase>
    with _$FinancialReceiptsDaoMixin {
  FinancialReceiptsDao(super.db);

  Future<List<FinancialReceiptRow>> getAllOrdered() {
    return (select(financialReceipts)
          ..orderBy([(row) => OrderingTerm.desc(row.issuedAt)]))
        .get();
  }

  Future<FinancialReceiptRow?> getById(String id) {
    return (select(
      financialReceipts,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<List<FinancialReceiptRow>> getAllByEntryId(String entryId) {
    return (select(financialReceipts)
          ..where((row) => row.entryId.equals(entryId))
          ..orderBy([(row) => OrderingTerm.asc(row.issuedAt)]))
        .get();
  }

  Future<List<FinancialReceiptRow>> getAllByEntryIds(
    Iterable<String> entryIds,
  ) async {
    final ids = entryIds.toSet().toList(growable: false);
    if (ids.isEmpty) {
      return const <FinancialReceiptRow>[];
    }
    return (select(financialReceipts)
          ..where((row) => row.entryId.isIn(ids))
          ..orderBy([(row) => OrderingTerm.asc(row.issuedAt)]))
        .get();
  }

  Future<List<FinancialReceiptIssueRow>> getIssuesOrdered(String receiptId) {
    return (select(financialReceiptIssues)
          ..where((row) => row.receiptId.equals(receiptId))
          ..orderBy([(row) => OrderingTerm.asc(row.copyNumber)]))
        .get();
  }

  Future<void> insertRow(FinancialReceiptsCompanion row) {
    return into(financialReceipts).insert(row);
  }

  Future<bool> updateRow(FinancialReceiptsCompanion row) {
    return update(financialReceipts).replace(row);
  }

  Future<void> insertIssueRow(FinancialReceiptIssuesCompanion row) {
    return into(financialReceiptIssues).insert(row);
  }
}
