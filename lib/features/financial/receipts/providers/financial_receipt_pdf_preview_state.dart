import 'dart:typed_data';

import '../../models/financial_receipt.dart';

/// Estado da pré-visualização do PDF do recibo.
sealed class FinancialReceiptPdfPreviewState {
  const FinancialReceiptPdfPreviewState();
}

class FinancialReceiptPdfPreviewNotFound
    extends FinancialReceiptPdfPreviewState {
  const FinancialReceiptPdfPreviewNotFound();
}

class FinancialReceiptPdfPreviewFailed extends FinancialReceiptPdfPreviewState {
  const FinancialReceiptPdfPreviewFailed(this.message);

  final String message;
}

class FinancialReceiptPdfPreviewReady extends FinancialReceiptPdfPreviewState {
  const FinancialReceiptPdfPreviewReady({
    required this.receipt,
    required this.bytes,
    required this.filename,
    required this.copyNumber,
    required this.issuedAt,
  });

  final FinancialReceipt receipt;
  final Uint8List bytes;
  final String filename;
  final int copyNumber;
  final DateTime issuedAt;

  String get copyLabel => '$copyNumberª via';
}
