import 'package:eventpro/features/financial/data/repositories/financial_receipt_repository.dart';
import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/models/financial_receipt_issue.dart';

/// Repositório em memória com a MESMA semântica do Drift: números anuais
/// monotônicos, primeira via gravada atomicamente com o documento e histórico
/// de vias preservado.
class FakeFinancialReceiptRepository implements FinancialReceiptRepository {
  FakeFinancialReceiptRepository({
    List<FinancialReceipt>? initialReceipts,
    Map<String, List<FinancialReceiptIssue>>? initialIssues,
  }) : _receipts = List<FinancialReceipt>.from(initialReceipts ?? const []),
       _issues = {
         for (final entry in (initialIssues ?? const {}).entries)
           entry.key: List<FinancialReceiptIssue>.from(entry.value),
       };

  final List<FinancialReceipt> _receipts;
  final Map<String, List<FinancialReceiptIssue>> _issues;
  final Map<int, int> _sequences = {};

  var shouldFailOnNextOperation = false;

  @override
  Future<List<FinancialReceipt>> listAll() async {
    return List<FinancialReceipt>.unmodifiable(_receipts);
  }

  @override
  Future<FinancialReceipt?> findById(String id) async {
    for (final receipt in _receipts) {
      if (receipt.id == id) {
        return receipt;
      }
    }
    return null;
  }

  @override
  Future<List<FinancialReceipt>> listByEntryId(String entryId) async {
    return List<FinancialReceipt>.unmodifiable(
      _receipts.where((receipt) => receipt.entryId == entryId),
    );
  }

  @override
  Future<List<FinancialReceipt>> listByEntryIds(
    Iterable<String> entryIds,
  ) async {
    final ids = entryIds.toSet();
    return List<FinancialReceipt>.unmodifiable(
      _receipts.where((receipt) => ids.contains(receipt.entryId)),
    );
  }

  @override
  Future<List<FinancialReceiptIssue>> listIssues(String receiptId) async {
    final issues = _issues[receiptId] ?? const <FinancialReceiptIssue>[];
    return List<FinancialReceiptIssue>.unmodifiable(
      [...issues]..sort((a, b) => a.copyNumber.compareTo(b.copyNumber)),
    );
  }

  @override
  Future<int> reserveNextNumber(int year) async {
    final next = (_sequences[year] ?? _lastSequenceIn(year)) + 1;
    _sequences[year] = next;
    return next;
  }

  int _lastSequenceIn(int year) {
    var last = 0;
    for (final receipt in _receipts) {
      if (receipt.year == year && receipt.sequence > last) {
        last = receipt.sequence;
      }
    }
    return last;
  }

  @override
  Future<void> insertWithFirstIssue({
    required FinancialReceipt receipt,
    required FinancialReceiptIssue issue,
  }) async {
    _failIfRequested();
    _receipts.add(receipt);
    _issues.putIfAbsent(receipt.id, () => []).add(issue);
  }

  @override
  Future<void> updateWithIssue({
    required FinancialReceipt receipt,
    required FinancialReceiptIssue issue,
  }) async {
    _failIfRequested();
    _replace(receipt);
    _issues.putIfAbsent(receipt.id, () => []).add(issue);
  }

  @override
  Future<void> update(FinancialReceipt receipt) async {
    _failIfRequested();
    _replace(receipt);
  }

  void _replace(FinancialReceipt receipt) {
    final index = _receipts.indexWhere((item) => item.id == receipt.id);
    if (index < 0) {
      throw StateError('FinancialReceipt not found for update: ${receipt.id}');
    }
    _receipts[index] = receipt;
  }

  void _failIfRequested() {
    if (shouldFailOnNextOperation) {
      shouldFailOnNextOperation = false;
      throw StateError('Falha simulada de escrita');
    }
  }
}
