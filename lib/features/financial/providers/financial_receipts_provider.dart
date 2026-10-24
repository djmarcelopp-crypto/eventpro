import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/financial_receipt_repository.dart';
import '../models/financial_entry.dart';
import '../models/financial_receipt.dart';
import '../models/financial_receipt_draft.dart';
import '../models/financial_receipt_eligibility.dart';
import '../models/financial_receipt_issue.dart';
import '../models/financial_receipt_write_result.dart';
import '../utils/financial_receipt_service.dart';
import 'financial_receipt_repository_provider.dart';
import 'financial_receipt_service_provider.dart';

/// Estado dos recibos emitidos.
///
/// Fonte única de leitura da UI: histórico, detalhe do lançamento e tabela
/// consultam este notifier. Toda escrita passa pelo
/// [FinancialReceiptService] — o notifier nunca aplica regra de negócio.
class FinancialReceiptsNotifier extends AsyncNotifier<List<FinancialReceipt>> {
  FinancialReceiptRepository get _repository =>
      ref.read(financialReceiptRepositoryProvider);

  FinancialReceiptService get _service =>
      ref.read(financialReceiptServiceProvider);

  @override
  Future<List<FinancialReceipt>> build() {
    return _repository.listAll();
  }

  /// Substitui o estado por [receipts] (hidratação em testes).
  void hydrate(List<FinancialReceipt> receipts) {
    state = AsyncValue.data(List<FinancialReceipt>.unmodifiable(receipts));
  }

  List<FinancialReceipt> forEntry(String entryId) {
    final current = state.value ?? const <FinancialReceipt>[];
    final matches = current
        .where((receipt) => receipt.entryId == entryId)
        .toList(growable: false);
    return List<FinancialReceipt>.unmodifiable(matches);
  }

  FinancialReceipt? findById(String id) {
    for (final receipt in state.value ?? const <FinancialReceipt>[]) {
      if (receipt.id == id) {
        return receipt;
      }
    }
    return null;
  }

  /// Recibo mais recente (não cancelado) de um lançamento, se existir.
  FinancialReceipt? latestActiveForEntry(String entryId) {
    final active = forEntry(
      entryId,
    ).where((receipt) => !receipt.isCancelled).toList(growable: false);
    if (active.isEmpty) {
      return null;
    }
    return active.reduce(
      (a, b) => a.issuedAt.isAfter(b.issuedAt) ? a : b,
    );
  }

  Future<FinancialReceiptEligibility> eligibilityFor(
    FinancialEntry entry,
  ) {
    return _service.evaluate(entry);
  }

  Future<FinancialReceiptWriteResult> issue(FinancialReceiptDraft draft) async {
    final result = await _service.issue(draft);
    if (result.isSuccess) {
      await _reload();
    }
    return result;
  }

  Future<FinancialReceiptWriteResult> issueCopy(String receiptId) async {
    final result = await _service.issueCopy(receiptId);
    if (result.isSuccess) {
      await _reload();
    }
    return result;
  }

  Future<FinancialReceiptWriteResult> cancel(
    String receiptId, {
    required String reason,
  }) async {
    final result = await _service.cancel(receiptId, reason: reason);
    if (result.isSuccess) {
      await _reload();
    }
    return result;
  }

  Future<List<FinancialReceiptIssue>> issues(String receiptId) {
    return _repository.listIssues(receiptId);
  }

  Future<void> reload() => _reload();

  Future<void> _reload() async {
    final receipts = await _repository.listAll();
    state = AsyncValue.data(List<FinancialReceipt>.unmodifiable(receipts));
  }
}

final financialReceiptsProvider =
    AsyncNotifierProvider<FinancialReceiptsNotifier, List<FinancialReceipt>>(
      FinancialReceiptsNotifier.new,
    );
