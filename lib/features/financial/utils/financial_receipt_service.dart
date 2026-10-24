import 'package:uuid/uuid.dart';

import '../data/repositories/financial_entry_repository.dart';
import '../data/repositories/financial_receipt_repository.dart';
import '../models/financial_entry.dart';
import '../models/financial_receipt.dart';
import '../models/financial_receipt_draft.dart';
import '../models/financial_receipt_eligibility.dart';
import '../models/financial_receipt_issue.dart';
import '../models/financial_receipt_status.dart';
import '../models/financial_receipt_write_result.dart';
import 'financial_receipt_date_formatter.dart';
import 'financial_receipt_number_formatter.dart';

/// Regras de negócio dos recibos do Financeiro.
///
/// Princípios que este serviço garante (e que os testes cobrem):
/// * recibo só existe para **receita confirmada** — nunca para receita
///   prevista, despesa ou estorno;
/// * emitir recibo **não altera o lançamento**: nenhum `update` é feito em
///   `FinancialEntry`, nenhuma baixa é simulada, nenhum pagamento é inventado;
/// * o valor do recibo é o **efetivamente recebido**, e o saldo restante é
///   sempre explícito — pagamento parcial nunca é apresentado como quitação;
/// * o número é único, monotônico por ano e nunca reutilizado;
/// * segunda via **não cria documento novo**: mesmo número, mesma numeração,
///   apenas mais uma emissão registrada no histórico;
/// * cancelamento é lógico (status + motivo + data), preservando o histórico.
class FinancialReceiptService {
  FinancialReceiptService({
    required FinancialReceiptRepository receiptRepository,
    required FinancialEntryRepository entryRepository,
    DateTime Function()? clock,
  }) : _receiptRepository = receiptRepository,
       _entryRepository = entryRepository,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final FinancialReceiptRepository _receiptRepository;
  final FinancialEntryRepository _entryRepository;

  /// Injectable clock — defaults to [DateTime.now]. Never call
  /// `DateTime.now` directly anywhere else in this class.
  final DateTime Function() _clock;

  static const notFoundMessage = 'Lançamento não encontrado.';
  static const notIncomeMessage =
      'Recibos são emitidos apenas para lançamentos de receita.';
  static const reversalEntryMessage =
      'Este lançamento é um estorno e não pode gerar recibo.';
  static const pendingMessage =
      'Este lançamento está pendente. Registre o recebimento antes de emitir '
      'o recibo.';
  static const noAmountMessage =
      'O lançamento não possui valor para emissão de recibo.';
  static const alreadyReversedMessage =
      'O pagamento deste lançamento foi estornado. Não é possível emitir '
      'recibo.';
  static const fullyReceivedMessage =
      'O valor integral deste lançamento já foi recebido em recibos '
      'anteriores.';
  static const cancelledSecondCopyMessage =
      'Recibo cancelado não pode receber segunda via.';
  static const alreadyCancelledMessage = 'Este recibo já está cancelado.';

  /// Avalia se [entry] pode gerar recibo agora e, se puder, quanto ainda falta
  /// receber.
  Future<FinancialReceiptEligibility> evaluate(FinancialEntry entry) async {
    final receipts = await _receiptRepository.listByEntryId(entry.id);
    final active = receipts.where((receipt) => !receipt.isCancelled);
    final received = active.fold<int>(
      0,
      (total, receipt) => total + receipt.receivedAmountCents,
    );
    final remaining = entry.amountCents - received;
    final normalizedRemaining = remaining < 0 ? 0 : remaining;

    if (entry.isReversal) {
      return FinancialReceiptEligibility.blocked(
        reversalEntryMessage,
        alreadyReceivedCents: received,
        remainingCents: normalizedRemaining,
      );
    }
    if (!entry.isIncome) {
      return FinancialReceiptEligibility.blocked(
        notIncomeMessage,
        alreadyReceivedCents: received,
        remainingCents: normalizedRemaining,
      );
    }
    if (!entry.isPaid) {
      return FinancialReceiptEligibility.blocked(
        pendingMessage,
        alreadyReceivedCents: received,
        remainingCents: normalizedRemaining,
      );
    }
    if (entry.amountCents <= 0) {
      return FinancialReceiptEligibility.blocked(
        noAmountMessage,
        alreadyReceivedCents: received,
        remainingCents: normalizedRemaining,
      );
    }

    // Estorno do lançamento: a receita original continua existindo, mas não é
    // mais um recebimento legítimo — nenhum recibo pode ser emitido a partir
    // dela.
    final reversal = await _entryRepository.findByReversesEntryId(entry.id);
    if (reversal != null) {
      return FinancialReceiptEligibility.blocked(
        alreadyReversedMessage,
        alreadyReceivedCents: received,
        remainingCents: normalizedRemaining,
      );
    }

    if (normalizedRemaining <= 0) {
      return FinancialReceiptEligibility.blocked(
        fullyReceivedMessage,
        alreadyReceivedCents: received,
        remainingCents: 0,
      );
    }

    return FinancialReceiptEligibility.allowed(
      alreadyReceivedCents: received,
      remainingCents: normalizedRemaining,
    );
  }

  /// Emite a primeira via de um recibo para o lançamento de [FinancialReceiptDraft].
  Future<FinancialReceiptWriteResult> issue(FinancialReceiptDraft draft) async {
    final entry = await _entryRepository.findById(draft.entryId);
    if (entry == null) {
      return FinancialReceiptWriteResult.blocked(notFoundMessage);
    }

    final eligibility = await evaluate(entry);
    if (!eligibility.canIssue) {
      return FinancialReceiptWriteResult.blocked(
        eligibility.blockedReason ?? notFoundMessage,
      );
    }

    final errors = <String>[];
    if (draft.receivedAmountCents <= 0) {
      errors.add('Informe um valor recebido maior que zero.');
    } else if (draft.receivedAmountCents > eligibility.remainingCents) {
      errors.add(
        'O valor recebido não pode ser maior que o saldo restante do '
        'lançamento.',
      );
    }
    if (draft.snapshot.payerName.trim().isEmpty) {
      errors.add('Informe o nome do pagador.');
    }
    if (draft.snapshot.serviceDescription.trim().isEmpty) {
      errors.add('Informe a descrição do serviço prestado.');
    }
    if (draft.snapshot.providerName.trim().isEmpty) {
      errors.add(
        'Complete o nome da empresa no cadastro antes de emitir o recibo.',
      );
    }
    if (errors.isNotEmpty) {
      return FinancialReceiptWriteResult.validationFailed(errors);
    }

    final now = _clock();
    final issuedDate = FinancialReceiptDateFormatter.dateOnly(now);
    final year = now.year;
    final sequence = await _receiptRepository.reserveNextNumber(year);
    final id = _uuid.v7();

    final receipt = FinancialReceipt(
      id: id,
      entryId: entry.id,
      number: FinancialReceiptNumberFormatter.format(
        year: year,
        sequence: sequence,
      ),
      year: year,
      sequence: sequence,
      status: FinancialReceiptStatus.issued,
      copyCount: 1,
      receivedAmountCents: draft.receivedAmountCents,
      entryAmountCents: entry.amountCents,
      remainingAmountCents:
          eligibility.remainingCents - draft.receivedAmountCents,
      paymentMethod: draft.paymentMethod,
      providerName: draft.snapshot.providerName.trim(),
      providerLegalName: _clean(draft.snapshot.providerLegalName),
      providerDocument: _clean(draft.snapshot.providerDocument),
      providerAddress: _clean(draft.snapshot.providerAddress),
      providerPhone: _clean(draft.snapshot.providerPhone),
      providerEmail: _clean(draft.snapshot.providerEmail),
      payerName: draft.snapshot.payerName.trim(),
      payerDocument: _clean(draft.snapshot.payerDocument),
      serviceDescription: draft.snapshot.serviceDescription.trim(),
      quoteNumber: _clean(draft.snapshot.quoteNumber),
      eventName: _clean(draft.snapshot.eventName),
      eventDate: draft.snapshot.eventDate,
      issuedPlace: _clean(draft.snapshot.issuedPlace),
      issuedAt: now,
      issuedDate: issuedDate,
      lastIssuedAt: now,
      createdAt: now,
      updatedAt: now,
    );

    final firstIssue = FinancialReceiptIssue(
      id: _uuid.v7(),
      receiptId: id,
      copyNumber: 1,
      issuedAt: now,
      issuedDate: issuedDate,
    );

    try {
      await _receiptRepository.insertWithFirstIssue(
        receipt: receipt,
        issue: firstIssue,
      );
      return FinancialReceiptWriteResult.success(receipt);
    } catch (_) {
      return FinancialReceiptWriteResult.failure();
    }
  }

  /// Emite a próxima via do MESMO documento (mesmo número).
  Future<FinancialReceiptWriteResult> issueCopy(String receiptId) async {
    final receipt = await _receiptRepository.findById(receiptId);
    if (receipt == null) {
      return FinancialReceiptWriteResult.notFound();
    }
    if (receipt.isCancelled) {
      return FinancialReceiptWriteResult.blocked(cancelledSecondCopyMessage);
    }

    final entry = await _entryRepository.findById(receipt.entryId);
    if (entry != null) {
      final reversal = await _entryRepository.findByReversesEntryId(entry.id);
      if (reversal != null) {
        return FinancialReceiptWriteResult.blocked(alreadyReversedMessage);
      }
    }

    final now = _clock();
    final updated = receipt.copyWith(
      copyCount: receipt.copyCount + 1,
      lastIssuedAt: now,
      updatedAt: now,
    );
    final issue = FinancialReceiptIssue(
      id: _uuid.v7(),
      receiptId: receipt.id,
      copyNumber: updated.copyCount,
      issuedAt: now,
      issuedDate: FinancialReceiptDateFormatter.dateOnly(now),
    );

    try {
      await _receiptRepository.updateWithIssue(receipt: updated, issue: issue);
      return FinancialReceiptWriteResult.success(updated);
    } catch (_) {
      return FinancialReceiptWriteResult.failure();
    }
  }

  /// Cancela o recibo preservando o histórico (nunca apaga).
  Future<FinancialReceiptWriteResult> cancel(
    String receiptId, {
    required String reason,
  }) async {
    final receipt = await _receiptRepository.findById(receiptId);
    if (receipt == null) {
      return FinancialReceiptWriteResult.notFound();
    }
    if (receipt.isCancelled) {
      return FinancialReceiptWriteResult.blocked(alreadyCancelledMessage);
    }

    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      return FinancialReceiptWriteResult.validationFailed(const [
        'Informe o motivo do cancelamento.',
      ]);
    }

    final now = _clock();
    final updated = receipt.copyWith(
      status: FinancialReceiptStatus.cancelled,
      cancelledAt: now,
      cancelReason: trimmedReason,
      updatedAt: now,
    );

    try {
      await _receiptRepository.update(updated);
      return FinancialReceiptWriteResult.success(updated);
    } catch (_) {
      return FinancialReceiptWriteResult.failure();
    }
  }

  /// Cancela todos os recibos ativos de [entryId] — usado quando a receita
  /// original é estornada. Retorna quantos documentos foram cancelados.
  ///
  /// Nunca é chamado durante a emissão: cancelar é consequência de um estorno
  /// real, não de uma tentativa de emissão.
  Future<int> cancelActiveForEntry(
    String entryId, {
    required String reason,
  }) async {
    final receipts = await _receiptRepository.listByEntryId(entryId);
    final now = _clock();
    var cancelled = 0;
    for (final receipt in receipts) {
      if (receipt.isCancelled) {
        continue;
      }
      final updated = receipt.copyWith(
        status: FinancialReceiptStatus.cancelled,
        cancelledAt: now,
        cancelReason: reason.trim().isEmpty ? 'Estorno do recebimento' : reason,
        updatedAt: now,
      );
      try {
        await _receiptRepository.update(updated);
        cancelled++;
      } catch (_) {
        // Não interrompe o estorno por causa de um recibo: o estorno é a
        // operação crítica; o recibo restante continua visível e pode ser
        // cancelado manualmente.
      }
    }
    return cancelled;
  }

  /// Recibos ativos (não cancelados) de um lançamento.
  Future<List<FinancialReceipt>> activeForEntry(String entryId) async {
    final receipts = await _receiptRepository.listByEntryId(entryId);
    return receipts
        .where((receipt) => !receipt.isCancelled)
        .toList(growable: false);
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}
