import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/financial/data/mappers/financial_receipt_mapper.dart';
import 'package:eventpro/features/financial/data/repositories/financial_receipt_repository.dart';
import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/models/financial_receipt_issue.dart';

class DriftFinancialReceiptRepository implements FinancialReceiptRepository {
  DriftFinancialReceiptRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<FinancialReceipt>> listAll() async {
    final rows = await _database.financialReceiptsDao.getAllOrdered();
    return rows.map(FinancialReceiptMapper.toDomain).toList(growable: false);
  }

  @override
  Future<FinancialReceipt?> findById(String id) async {
    final row = await _database.financialReceiptsDao.getById(id);
    if (row == null) {
      return null;
    }
    return FinancialReceiptMapper.toDomain(row);
  }

  @override
  Future<List<FinancialReceipt>> listByEntryId(String entryId) async {
    final rows = await _database.financialReceiptsDao.getAllByEntryId(entryId);
    return rows.map(FinancialReceiptMapper.toDomain).toList(growable: false);
  }

  @override
  Future<List<FinancialReceipt>> listByEntryIds(
    Iterable<String> entryIds,
  ) async {
    final rows = await _database.financialReceiptsDao.getAllByEntryIds(
      entryIds,
    );
    return rows.map(FinancialReceiptMapper.toDomain).toList(growable: false);
  }

  @override
  Future<List<FinancialReceiptIssue>> listIssues(String receiptId) async {
    final rows = await _database.financialReceiptsDao.getIssuesOrdered(
      receiptId,
    );
    return rows.map(FinancialReceiptMapper.issueToDomain).toList(
      growable: false,
    );
  }

  @override
  Future<int> reserveNextNumber(int year) {
    return _database.financialReceiptNumberSequencesDao.reserveNext(year);
  }

  @override
  Future<void> insertWithFirstIssue({
    required FinancialReceipt receipt,
    required FinancialReceiptIssue issue,
  }) async {
    await _database.transaction(() async {
      await _database.financialReceiptsDao.insertRow(
        FinancialReceiptMapper.toCompanion(receipt),
      );
      await _database.financialReceiptsDao.insertIssueRow(
        FinancialReceiptMapper.issueToCompanion(issue),
      );
    });
  }

  @override
  Future<void> updateWithIssue({
    required FinancialReceipt receipt,
    required FinancialReceiptIssue issue,
  }) async {
    await _database.transaction(() async {
      final updated = await _database.financialReceiptsDao.updateRow(
        FinancialReceiptMapper.toCompanion(receipt),
      );
      if (!updated) {
        throw StateError('FinancialReceipt not found for update: ${receipt.id}');
      }
      await _database.financialReceiptsDao.insertIssueRow(
        FinancialReceiptMapper.issueToCompanion(issue),
      );
    });
  }

  @override
  Future<void> update(FinancialReceipt receipt) async {
    final updated = await _database.financialReceiptsDao.updateRow(
      FinancialReceiptMapper.toCompanion(receipt),
    );
    if (!updated) {
      throw StateError('FinancialReceipt not found for update: ${receipt.id}');
    }
  }
}
