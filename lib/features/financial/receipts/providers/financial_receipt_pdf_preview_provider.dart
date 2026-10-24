import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/financial_receipt.dart';
import '../../providers/financial_receipts_provider.dart';
import '../../utils/financial_receipt_date_formatter.dart';
import '../pdf/models/financial_receipt_pdf_data.dart';
import '../pdf/providers/financial_receipt_pdf_providers.dart';
import '../pdf/utils/financial_receipt_filename.dart';
import 'financial_receipt_pdf_preview_state.dart';

/// Identifica exatamente qual via deve ser renderizada.
///
/// Sem [copyNumber]/[issuedAt] a tela mostra a emissão mais recente do
/// documento; com eles, reabre aquela via específica (histórico de 2ª via).
class FinancialReceiptPreviewRequest {
  const FinancialReceiptPreviewRequest({
    required this.receiptId,
    this.copyNumber,
    this.issuedAt,
  });

  final String receiptId;
  final int? copyNumber;
  final DateTime? issuedAt;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FinancialReceiptPreviewRequest &&
            other.receiptId == receiptId &&
            other.copyNumber == copyNumber &&
            other.issuedAt == issuedAt;
  }

  @override
  int get hashCode => Object.hash(receiptId, copyNumber, issuedAt);
}

/// Gera o PDF real do recibo.
///
/// A pré-visualização usa EXATAMENTE o mesmo gerador da exportação — não existe
/// um "preview" desenhado à parte. Nenhuma operação aqui altera o recibo ou o
/// lançamento: gerar é somente leitura.
final financialReceiptPdfPreviewProvider = FutureProvider.autoDispose
    .family<FinancialReceiptPdfPreviewState, FinancialReceiptPreviewRequest>(
      (ref, request) async {
        final receipts = await ref.watch(financialReceiptsProvider.future);
        final receipt = _find(receipts, request.receiptId);
        if (receipt == null) {
          return const FinancialReceiptPdfPreviewNotFound();
        }

        final copyNumber = request.copyNumber ?? receipt.copyCount;
        final issuedAt = request.issuedAt ?? receipt.lastIssuedAt;

        try {
          final fonts = await ref.watch(financialReceiptPdfFontsProvider.future);
          final logo = await ref.watch(financialReceiptLogoProvider.future);
          final bytes = await ref
              .read(financialReceiptPdfGeneratorProvider)
              .generate(
                data: FinancialReceiptPdfData(
                  receipt: receipt,
                  copyNumber: copyNumber,
                  issuedAt: issuedAt,
                  logoBytes: logo,
                ),
                fonts: fonts,
              );

          return FinancialReceiptPdfPreviewReady(
            receipt: receipt,
            bytes: bytes,
            filename: FinancialReceiptFilename.forReceipt(
              receipt,
              copyNumber: copyNumber,
            ),
            copyNumber: copyNumber,
            issuedAt: issuedAt,
          );
        } catch (_) {
          return const FinancialReceiptPdfPreviewFailed(
            'Não foi possível gerar o PDF do recibo.',
          );
        }
      },
    );

FinancialReceipt? _find(List<FinancialReceipt> receipts, String id) {
  for (final receipt in receipts) {
    if (receipt.id == id) {
      return receipt;
    }
  }
  return null;
}

/// Rótulo da via em exibição (`1ª via`, `2ª via`…).
String financialReceiptCopyLabel(int copyNumber) => '$copyNumberª via';

/// Data/hora de emissão da via, já formatada.
String financialReceiptIssuedLabel(DateTime issuedAt) {
  return FinancialReceiptDateFormatter.dateTime(issuedAt);
}
