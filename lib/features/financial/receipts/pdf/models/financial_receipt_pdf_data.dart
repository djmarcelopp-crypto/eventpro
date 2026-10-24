import 'dart:typed_data';

import 'package:eventpro/features/financial/models/financial_receipt.dart';

/// Tudo o que o PDF do recibo precisa — nada além disso é consultado na hora
/// de desenhar o documento.
///
/// `copyNumber` e `issuedAt` são passados explicitamente porque a mesma
/// reimpressão de uma segunda via antiga deve continuar saindo como "2ª via"
/// naquela data, e não como a emissão mais recente do documento.
class FinancialReceiptPdfData {
  const FinancialReceiptPdfData({
    required this.receipt,
    required this.copyNumber,
    required this.issuedAt,
    this.logoBytes,
  });

  final FinancialReceipt receipt;
  final int copyNumber;
  final DateTime issuedAt;
  final Uint8List? logoBytes;

  bool get isCancelled => receipt.isCancelled;
  bool get isPartial => receipt.isPartial;

  /// Rótulo de via exibido no documento (`1ª via`, `2ª via`…).
  String get copyLabel => '$copyNumberª via';
}
