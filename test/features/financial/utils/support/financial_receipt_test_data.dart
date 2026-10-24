import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/models/financial_receipt_draft.dart';
import 'package:eventpro/features/financial/models/financial_receipt_payment_method.dart';
import 'package:eventpro/features/financial/models/financial_receipt_status.dart';

final _createdAt = DateTime(2026, 10, 1, 10);

FinancialEntry paidIncomeEntry({
  String id = 'entry-income',
  int amountCents = 500000,
  String description = 'Evento corporativo',
  String? quoteId,
  DateTime? date,
}) {
  return FinancialEntry(
    id: id,
    kind: FinancialFlowKind.income,
    description: description,
    amountCents: amountCents,
    date: date ?? DateTime(2026, 10, 20),
    categoryId: 'cat-income',
    status: FinancialEntryStatus.paid,
    paidAt: DateTime(2026, 10, 20, 18),
    quoteId: quoteId,
    createdAt: _createdAt,
    updatedAt: _createdAt,
  );
}

FinancialEntry pendingIncomeEntry({
  String id = 'entry-pending',
  int amountCents = 500000,
}) {
  return FinancialEntry(
    id: id,
    kind: FinancialFlowKind.income,
    description: 'Receita prevista',
    amountCents: amountCents,
    date: DateTime(2026, 10, 20),
    categoryId: 'cat-income',
    status: FinancialEntryStatus.pending,
    createdAt: _createdAt,
    updatedAt: _createdAt,
  );
}

FinancialEntry expenseEntry({
  String id = 'entry-expense',
  int amountCents = 500000,
}) {
  return FinancialEntry(
    id: id,
    kind: FinancialFlowKind.expense,
    description: 'Locação de equipamento',
    amountCents: amountCents,
    date: DateTime(2026, 10, 20),
    categoryId: 'cat-expense',
    status: FinancialEntryStatus.paid,
    paidAt: DateTime(2026, 10, 20, 18),
    createdAt: _createdAt,
    updatedAt: _createdAt,
  );
}

FinancialEntry reversalExpenseEntry({
  String id = 'entry-reversal',
  int amountCents = 500000,
  String? reversesEntryId = 'entry-reversed',
}) {
  return FinancialEntry(
    id: id,
    kind: FinancialFlowKind.expense,
    description: 'Estorno da fatura INV-2026-0001',
    amountCents: amountCents,
    date: DateTime(2026, 10, 20),
    categoryId: 'cat-expense',
    status: FinancialEntryStatus.paid,
    paidAt: DateTime(2026, 10, 20, 18),
    reversesEntryId: reversesEntryId,
    createdAt: _createdAt,
    updatedAt: _createdAt,
  );
}

FinancialReceiptDraft receiptDraft({
  required String entryId,
  required int receivedAmountCents,
  FinancialReceiptPaymentMethod? paymentMethod,
  String payerName = 'Cliente Teste',
  String payerDocument = '123.456.789-00',
  String serviceDescription = 'Evento corporativo — DJ e estrutura',
  String providerName = 'DJ Marcelo PP Festas e Eventos',
  String? providerDocument = '12.345.678/0001-90',
  String? providerAddress = 'Rua das Flores, 100, Campo Grande, MS',
  String? quoteNumber,
  String? eventName,
  DateTime? eventDate,
  String? issuedPlace = 'Campo Grande/MS',
}) {
  return FinancialReceiptDraft(
    entryId: entryId,
    receivedAmountCents: receivedAmountCents,
    paymentMethod: paymentMethod,
    snapshot: FinancialReceiptSnapshot(
      providerName: providerName,
      providerLegalName: 'Marcelo PP Produções LTDA',
      providerDocument: providerDocument,
      providerAddress: providerAddress,
      providerPhone: '(67) 99999-0000',
      providerEmail: 'contato@djmarcelopp.com',
      payerName: payerName,
      payerDocument: payerDocument,
      serviceDescription: serviceDescription,
      quoteNumber: quoteNumber,
      eventName: eventName,
      eventDate: eventDate,
      issuedPlace: issuedPlace,
    ),
  );
}

/// Recibo de exemplo para testes de UI/PDF.
FinancialReceipt sampleReceipt({
  String id = 'receipt-1',
  String entryId = 'entry-income',
  String number = 'REC-2026-0001',
  int sequence = 1,
  int copyCount = 1,
  int receivedAmountCents = 500000,
  int entryAmountCents = 500000,
  int? remainingAmountCents,
  FinancialReceiptStatus status = FinancialReceiptStatus.issued,
  FinancialReceiptPaymentMethod? paymentMethod =
      FinancialReceiptPaymentMethod.pix,
  DateTime? issuedAt,
  DateTime? cancelledAt,
  String? cancelReason,
  bool withoutDocuments = false,
  String serviceDescription = 'Evento corporativo — DJ e estrutura',
}) {
  final issued = issuedAt ?? DateTime(2026, 10, 23, 22, 31);
  return FinancialReceipt(
    id: id,
    entryId: entryId,
    number: number,
    year: issued.year,
    sequence: sequence,
    status: status,
    copyCount: copyCount,
    receivedAmountCents: receivedAmountCents,
    entryAmountCents: entryAmountCents,
    remainingAmountCents:
        remainingAmountCents ?? (entryAmountCents - receivedAmountCents),
    paymentMethod: paymentMethod,
    providerName: 'DJ Marcelo PP Festas e Eventos',
    providerLegalName: 'Marcelo PP Produções LTDA',
    providerDocument: withoutDocuments ? null : '12.345.678/0001-90',
    providerAddress: 'Rua das Flores, 100, Campo Grande, MS',
    providerPhone: '(67) 99999-0000',
    providerEmail: 'contato@djmarcelopp.com',
    payerName: 'Cliente Teste',
    payerDocument: withoutDocuments ? null : '123.456.789-00',
    serviceDescription: serviceDescription,
    quoteNumber: 'ORC-2026-0007',
    eventName: 'Confraternização ACME',
    eventDate: DateTime(2026, 11, 14),
    issuedPlace: 'Campo Grande/MS',
    issuedAt: issued,
    issuedDate: DateTime(issued.year, issued.month, issued.day),
    lastIssuedAt: issued,
    cancelledAt: cancelledAt,
    cancelReason: cancelReason,
    createdAt: issued,
    updatedAt: cancelledAt ?? issued,
  );
}
