import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/civil_date_converter.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/models/financial_receipt_issue.dart';
import 'package:eventpro/features/financial/models/financial_receipt_payment_method.dart';
import 'package:eventpro/features/financial/models/financial_receipt_status.dart';

abstract class FinancialReceiptMapper {
  static FinancialReceipt toDomain(FinancialReceiptRow row) {
    return FinancialReceipt(
      id: row.id,
      entryId: row.entryId,
      number: row.number,
      year: row.year,
      sequence: row.sequence,
      status: FinancialReceiptStatus.values.byName(row.status),
      copyCount: row.copyCount,
      receivedAmountCents: row.receivedAmountCents,
      entryAmountCents: row.entryAmountCents,
      remainingAmountCents: row.remainingAmountCents,
      paymentMethod: FinancialReceiptPaymentMethodLabels.fromStorage(
        row.paymentMethod,
      ),
      providerName: row.providerName,
      providerLegalName: row.providerLegalName,
      providerDocument: row.providerDocument,
      providerAddress: row.providerAddress,
      providerPhone: row.providerPhone,
      providerEmail: row.providerEmail,
      payerName: row.payerName,
      payerDocument: row.payerDocument,
      serviceDescription: row.serviceDescription,
      quoteNumber: row.quoteNumber,
      eventName: row.eventName,
      eventDate: CivilDateConverter.fromIsoDate(row.eventDate),
      issuedPlace: row.issuedPlace,
      issuedAt: TimestampConverter.fromUtcMillis(row.issuedAt),
      issuedDate: CivilDateConverter.fromIsoDate(row.issuedDate)!,
      lastIssuedAt: TimestampConverter.fromUtcMillis(row.lastIssuedAt),
      cancelledAt: row.cancelledAt == null
          ? null
          : TimestampConverter.fromUtcMillis(row.cancelledAt!),
      cancelReason: row.cancelReason,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
    );
  }

  static FinancialReceiptIssue issueToDomain(FinancialReceiptIssueRow row) {
    return FinancialReceiptIssue(
      id: row.id,
      receiptId: row.receiptId,
      copyNumber: row.copyNumber,
      issuedAt: TimestampConverter.fromUtcMillis(row.issuedAt),
      issuedDate: CivilDateConverter.fromIsoDate(row.issuedDate)!,
    );
  }

  static FinancialReceiptsCompanion toCompanion(FinancialReceipt receipt) {
    return FinancialReceiptsCompanion.insert(
      id: receipt.id,
      entryId: receipt.entryId,
      number: receipt.number,
      year: receipt.year,
      sequence: receipt.sequence,
      status: receipt.status.name,
      copyCount: Value(receipt.copyCount),
      receivedAmountCents: receipt.receivedAmountCents,
      entryAmountCents: receipt.entryAmountCents,
      remainingAmountCents: receipt.remainingAmountCents,
      paymentMethod: Value(receipt.paymentMethod?.name),
      providerName: receipt.providerName,
      providerLegalName: Value(receipt.providerLegalName),
      providerDocument: Value(receipt.providerDocument),
      providerAddress: Value(receipt.providerAddress),
      providerPhone: Value(receipt.providerPhone),
      providerEmail: Value(receipt.providerEmail),
      payerName: receipt.payerName,
      payerDocument: Value(receipt.payerDocument),
      serviceDescription: receipt.serviceDescription,
      quoteNumber: Value(receipt.quoteNumber),
      eventName: Value(receipt.eventName),
      eventDate: Value(CivilDateConverter.toIsoDate(receipt.eventDate)),
      issuedPlace: Value(receipt.issuedPlace),
      issuedAt: TimestampConverter.toUtcMillis(receipt.issuedAt),
      issuedDate: CivilDateConverter.toIsoDate(receipt.issuedDate)!,
      lastIssuedAt: TimestampConverter.toUtcMillis(receipt.lastIssuedAt),
      cancelledAt: Value(
        receipt.cancelledAt == null
            ? null
            : TimestampConverter.toUtcMillis(receipt.cancelledAt!),
      ),
      cancelReason: Value(receipt.cancelReason),
      createdAt: TimestampConverter.toUtcMillis(receipt.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(receipt.updatedAt),
    );
  }

  static FinancialReceiptIssuesCompanion issueToCompanion(
    FinancialReceiptIssue issue,
  ) {
    return FinancialReceiptIssuesCompanion.insert(
      id: issue.id,
      receiptId: issue.receiptId,
      copyNumber: issue.copyNumber,
      issuedAt: TimestampConverter.toUtcMillis(issue.issuedAt),
      issuedDate: CivilDateConverter.toIsoDate(issue.issuedDate)!,
    );
  }
}
