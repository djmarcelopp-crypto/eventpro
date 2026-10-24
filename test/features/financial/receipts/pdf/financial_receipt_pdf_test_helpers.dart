import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/features/financial/receipts/pdf/theme/financial_receipt_pdf_fonts.dart';

const financialReceiptFontRegularPath = 'assets/fonts/Inter-Regular.ttf';
const financialReceiptFontSemiBoldPath = 'assets/fonts/Inter-SemiBold.ttf';
const financialReceiptFontDisplayPath = 'assets/fonts/PlayfairDisplay.ttf';

Future<FinancialReceiptPdfFonts> loadFinancialReceiptPdfTestFonts() async {
  final regular = await File(financialReceiptFontRegularPath).readAsBytes();
  final semiBold = await File(financialReceiptFontSemiBoldPath).readAsBytes();
  final display = await File(financialReceiptFontDisplayPath).readAsBytes();
  return FinancialReceiptPdfFonts.fromByteData(
    regularData: ByteData.sublistView(regular),
    semiBoldData: ByteData.sublistView(semiBold),
    displayData: ByteData.sublistView(display),
  );
}

bool hasPdfSignature(Uint8List bytes) {
  return bytes.length > 4 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46;
}

int estimatePdfPageCount(Uint8List bytes) {
  final content = String.fromCharCodes(bytes);
  return RegExp(r'/Type\s*/Page(?!s)').allMatches(content).length;
}
