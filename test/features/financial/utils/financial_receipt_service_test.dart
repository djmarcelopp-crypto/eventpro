import 'package:eventpro/features/financial/models/financial_receipt_draft.dart';
import 'package:eventpro/features/financial/models/financial_receipt_payment_method.dart';
import 'package:eventpro/features/financial/models/financial_receipt_status.dart';
import 'package:eventpro/features/financial/models/financial_receipt_write_result.dart';
import 'package:eventpro/features/financial/utils/financial_receipt_date_formatter.dart';
import 'package:eventpro/features/financial/utils/financial_receipt_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_financial_entry_repository.dart';
import '../fakes/fake_financial_receipt_repository.dart';
import 'support/financial_receipt_test_data.dart';

void main() {
  late FakeFinancialEntryRepository entryRepository;
  late FakeFinancialReceiptRepository receiptRepository;
  late FinancialReceiptService service;
  final now = DateTime(2026, 10, 23, 22, 31);

  setUp(() {
    entryRepository = FakeFinancialEntryRepository();
    receiptRepository = FakeFinancialReceiptRepository();
    service = FinancialReceiptService(
      receiptRepository: receiptRepository,
      entryRepository: entryRepository,
      clock: () => now,
    );
  });

  group('elegibilidade', () {
    test('receita paga permite emissão e expõe o saldo', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final eligibility = await service.evaluate(entry);

      expect(eligibility.canIssue, isTrue);
      expect(eligibility.alreadyReceivedCents, 0);
      expect(eligibility.remainingCents, 500000);
    });

    test('lançamento pendente é bloqueado', () async {
      final entry = pendingIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final eligibility = await service.evaluate(entry);

      expect(eligibility.canIssue, isFalse);
      expect(eligibility.blockedReason, FinancialReceiptService.pendingMessage);
    });

    test('despesa é bloqueada', () async {
      final entry = expenseEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final eligibility = await service.evaluate(entry);

      expect(eligibility.canIssue, isFalse);
      expect(
        eligibility.blockedReason,
        FinancialReceiptService.notIncomeMessage,
      );
    });

    test('estorno é bloqueado', () async {
      final entry = reversalExpenseEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final eligibility = await service.evaluate(entry);

      expect(eligibility.canIssue, isFalse);
      expect(
        eligibility.blockedReason,
        FinancialReceiptService.reversalEntryMessage,
      );
    });

    test('receita já estornada bloqueia novos recibos', () async {
      final original = paidIncomeEntry(amountCents: 500000);
      final reversal = reversalExpenseEntry(
        amountCents: 500000,
        reversesEntryId: original.id,
      );
      await entryRepository.insert(original);
      await entryRepository.insert(reversal);

      final eligibility = await service.evaluate(original);

      expect(eligibility.canIssue, isFalse);
      expect(
        eligibility.blockedReason,
        FinancialReceiptService.alreadyReversedMessage,
      );
    });

    test('após receber o valor integral, o saldo é zero', () async {
      final entry = paidIncomeEntry(amountCents: 100000);
      await entryRepository.insert(entry);

      final result = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );
      expect(result.isSuccess, isTrue);

      final eligibility = await service.evaluate(entry);
      expect(eligibility.canIssue, isFalse);
      expect(eligibility.remainingCents, 0);
      expect(
        eligibility.blockedReason,
        FinancialReceiptService.fullyReceivedMessage,
      );
    });
  });

  group('emissão', () {
    test('emite recibo integral com número, via única e snapshot', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final result = await service.issue(
        receiptDraft(
          entryId: entry.id,
          receivedAmountCents: 500000,
          paymentMethod: FinancialReceiptPaymentMethod.pix,
        ),
      );

      expect(result.isSuccess, isTrue);
      final receipt = result.receipt!;
      expect(receipt.number, 'REC-2026-0001');
      expect(receipt.status, FinancialReceiptStatus.issued);
      expect(receipt.copyCount, 1);
      expect(receipt.receivedAmountCents, 500000);
      expect(receipt.entryAmountCents, 500000);
      expect(receipt.remainingAmountCents, 0);
      expect(receipt.isSettled, isTrue);
      expect(receipt.paymentMethod, FinancialReceiptPaymentMethod.pix);
      expect(receipt.issuedAt, now);
      expect(receipt.issuedDate, DateTime(2026, 10, 23));
      expect(receipt.payerName, 'Cliente Teste');

      final issues = await receiptRepository.listIssues(receipt.id);
      expect(issues, hasLength(1));
      expect(issues.single.copyNumber, 1);
      expect(issues.single.label, '1ª via');
    });

    test('pagamento parcial mantém saldo explícito', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final result = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 200000),
      );

      expect(result.isSuccess, isTrue);
      final receipt = result.receipt!;
      expect(receipt.isPartial, isTrue);
      expect(receipt.isSettled, isFalse);
      expect(receipt.remainingAmountCents, 300000);
    });

    test('segunda emissão calcula o saldo a partir da primeira', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final first = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 200000),
      );
      final second = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 300000),
      );

      expect(first.isSuccess, isTrue);
      expect(second.isSuccess, isTrue);
      expect(second.receipt!.remainingAmountCents, 0);
      expect(second.receipt!.number, 'REC-2026-0002');
      expect((await service.evaluate(entry)).alreadyReceivedCents, 500000);
    });

    test('não altera o lançamento financeiro', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 200000),
      );

      final stored = await entryRepository.findById(entry.id);
      expect(stored, equals(entry));
    });

    test('rejeita valor maior que o saldo restante', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final result = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 600000),
      );

      expect(result.status, FinancialReceiptWriteStatus.validationFailed);
      expect(result.errors.join(' '), contains('saldo restante'));
      expect(await receiptRepository.listAll(), isEmpty);
    });

    test('rejeita valor zero', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final result = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 0),
      );

      expect(result.status, FinancialReceiptWriteStatus.validationFailed);
    });

    test('rejeita pagador vazio sem gravar recibo', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final result = await service.issue(
        receiptDraft(
          entryId: entry.id,
          receivedAmountCents: 100000,
        ).copyWithSnapshot(payerName: '   '),
      );

      expect(result.status, FinancialReceiptWriteStatus.validationFailed);
      expect(await receiptRepository.listAll(), isEmpty);
    });

    test('numeração é anual e monotônica', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final first = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );
      final second = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );

      expect(first.receipt!.number, 'REC-2026-0001');
      expect(second.receipt!.number, 'REC-2026-0002');
      expect(second.receipt!.sequence, 2);
    });

    test('numeração é única entre lançamentos distintos no mesmo ano', () async {
      final firstEntry = paidIncomeEntry(amountCents: 500000);
      final secondEntry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(firstEntry);
      await entryRepository.insert(secondEntry);

      final numbers = <String>[];
      for (final entryId in <String>[firstEntry.id, secondEntry.id]) {
        final result = await service.issue(
          receiptDraft(entryId: entryId, receivedAmountCents: 100000),
        );
        expect(result.isSuccess, isTrue);
        numbers.add(result.receipt!.number);
      }

      expect(numbers, <String>['REC-2026-0001', 'REC-2026-0002']);
      expect(numbers.toSet(), hasLength(numbers.length));
    });

    test('cancelar NÃO devolve o número: a sequência só avança', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final first = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );
      await service.cancel(first.receipt!.id, reason: 'Erro de digitação');

      final second = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );

      expect(second.receipt!.number, 'REC-2026-0002');
      expect(second.receipt!.number, isNot(first.receipt!.number));
    });

    test('a sequência é reiniciada por ano', () async {
      var current = DateTime(2026, 12, 31, 12);
      final yearService = FinancialReceiptService(
        receiptRepository: receiptRepository,
        entryRepository: entryRepository,
        clock: () => current,
      );
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);

      final from2026 = await yearService.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );
      current = DateTime(2027, 1, 2, 12);
      final from2027 = await yearService.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );

      expect(from2026.receipt!.number, 'REC-2026-0001');
      expect(from2026.receipt!.year, 2026);
      expect(from2027.receipt!.number, 'REC-2027-0001');
      expect(from2027.receipt!.year, 2027);
      expect(from2027.receipt!.sequence, 1);
    });

    test('falha de persistência retorna failure', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      receiptRepository.shouldFailOnNextOperation = true;

      final result = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );

      expect(result.status, FinancialReceiptWriteStatus.failure);
    });
  });

  group('segunda via', () {
    test('mantém o mesmo número e registra o histórico de vias', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );

      final copy = await service.issueCopy(issued.receipt!.id);

      expect(copy.isSuccess, isTrue);
      expect(copy.receipt!.number, issued.receipt!.number);
      expect(copy.receipt!.copyCount, 2);
      expect(await receiptRepository.listAll(), hasLength(1));

      final issues = await receiptRepository.listIssues(issued.receipt!.id);
      expect(issues, hasLength(2));
      expect(issues.map((issue) => issue.copyNumber), [1, 2]);
      expect(issues.last.label, '2ª via');
    });

    test('terceira via é numerada como 3ª via', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );

      await service.issueCopy(issued.receipt!.id);
      final third = await service.issueCopy(issued.receipt!.id);

      expect(third.receipt!.copyCount, 3);
      final issues = await receiptRepository.listIssues(issued.receipt!.id);
      expect(issues.last.label, '3ª via');
    });

    test('recibo cancelado não recebe nova via', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );
      await service.cancel(issued.receipt!.id, reason: 'Erro de digitação');

      final copy = await service.issueCopy(issued.receipt!.id);

      expect(copy.status, FinancialReceiptWriteStatus.blocked);
      expect(
        copy.errors.single,
        FinancialReceiptService.cancelledSecondCopyMessage,
      );
    });

    test('não emite via de recibo de receita estornada', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );
      await entryRepository.insert(
        reversalExpenseEntry(amountCents: 500000, reversesEntryId: entry.id),
      );

      final copy = await service.issueCopy(issued.receipt!.id);

      expect(copy.status, FinancialReceiptWriteStatus.blocked);
      expect(
        copy.errors.single,
        FinancialReceiptService.alreadyReversedMessage,
      );
    });
  });

  group('cancelamento', () {
    test('cancela preservando o documento e o motivo', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );

      final result = await service.cancel(
        issued.receipt!.id,
        reason: '  Estorno solicitado pelo cliente  ',
      );

      expect(result.isSuccess, isTrue);
      expect(result.receipt!.status, FinancialReceiptStatus.cancelled);
      expect(result.receipt!.cancelledAt, now);
      expect(result.receipt!.cancelReason, 'Estorno solicitado pelo cliente');
      expect(await receiptRepository.listAll(), hasLength(1));
    });

    test('exige motivo', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );

      final result = await service.cancel(issued.receipt!.id, reason: '   ');

      expect(result.status, FinancialReceiptWriteStatus.validationFailed);
    });

    test('não cancela duas vezes', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final issued = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );
      await service.cancel(issued.receipt!.id, reason: 'Duplicidade');

      final again = await service.cancel(issued.receipt!.id, reason: 'De novo');

      expect(again.status, FinancialReceiptWriteStatus.blocked);
      expect(
        again.errors.single,
        FinancialReceiptService.alreadyCancelledMessage,
      );
    });

    test('cancelamento por estorno atinge todos os recibos ativos', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 200000),
      );
      await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 100000),
      );

      final count = await service.cancelActiveForEntry(
        entry.id,
        reason: 'Estorno da fatura INV-2026-0001',
      );

      expect(count, 2);
      final stored = await receiptRepository.listAll();
      expect(stored, hasLength(2));
      expect(
        stored.every(
          (receipt) =>
              receipt.status == FinancialReceiptStatus.cancelled &&
              receipt.cancelReason == 'Estorno da fatura INV-2026-0001',
        ),
        isTrue,
      );
      expect(
        (await service.evaluate(entry)).alreadyReceivedCents,
        0,
        reason: 'recibos cancelados deixam de contar como recebimento',
      );
    });

    test('saldo considera apenas recibos ativos', () async {
      final entry = paidIncomeEntry(amountCents: 500000);
      await entryRepository.insert(entry);
      final receipt = await service.issue(
        receiptDraft(entryId: entry.id, receivedAmountCents: 500000),
      );
      await service.cancel(receipt.receipt!.id, reason: 'Duplicidade');

      final eligibility = await service.evaluate(entry);

      expect(eligibility.canIssue, isTrue);
      expect(eligibility.remainingCents, 500000);
      expect(eligibility.alreadyReceivedCents, 0);
    });
  });

  group('formatação de data do recibo', () {
    test('data longa em português', () {
      expect(
        FinancialReceiptDateFormatter.longDate(DateTime(2026, 10, 23)),
        '23 de outubro de 2026',
      );
    });

    test('data e hora de emissão', () {
      expect(
        FinancialReceiptDateFormatter.dateTime(DateTime(2026, 10, 23, 9, 5)),
        '23/10/2026 09:05',
      );
    });
  });
}

extension on FinancialReceiptDraft {
  FinancialReceiptDraft copyWithSnapshot({required String payerName}) {
    return FinancialReceiptDraft(
      entryId: entryId,
      receivedAmountCents: receivedAmountCents,
      paymentMethod: paymentMethod,
      snapshot: snapshot.copyWith(payerName: payerName),
    );
  }
}
