import 'package:flutter/services.dart' show rootBundle;

import '../theme/financial_receipt_pdf_fonts.dart';

/// Carrega as fontes do recibo dos mesmos assets usados pelos demais
/// documentos do OPPER PRO.
abstract class FinancialReceiptPdfFontLoader {
  static const regularAsset = 'assets/fonts/Inter-Regular.ttf';
  static const semiBoldAsset = 'assets/fonts/Inter-SemiBold.ttf';
  static const displayAsset = 'assets/fonts/PlayfairDisplay.ttf';

  static Future<FinancialReceiptPdfFonts> loadFromAssets() async {
    final regular = await rootBundle.load(regularAsset);
    final semiBold = await rootBundle.load(semiBoldAsset);
    final display = await rootBundle.load(displayAsset);
    return FinancialReceiptPdfFonts.fromByteData(
      regularData: regular,
      semiBoldData: semiBold,
      displayData: display,
    );
  }
}
