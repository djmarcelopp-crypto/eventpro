import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../quotes/pdf/theme/quote_pdf_fonts.dart';

/// Fontes do recibo: a mesma família tipográfica do restante do OPPER PRO
/// (Inter + Playfair Display), garantindo identidade visual sem carregar uma
/// stack tipográfica paralela.
class FinancialReceiptPdfFonts {
  const FinancialReceiptPdfFonts({
    required this.body,
    required this.display,
  });

  final QuotePdfFonts body;

  /// Serifa usada no título "RECIBO" e no valor em destaque.
  final pw.Font display;

  static FinancialReceiptPdfFonts fromByteData({
    required ByteData regularData,
    required ByteData semiBoldData,
    required ByteData displayData,
  }) {
    return FinancialReceiptPdfFonts(
      body: QuotePdfFonts.fromByteData(
        regularData: regularData,
        semiBoldData: semiBoldData,
      ),
      display: pw.Font.ttf(displayData),
    );
  }
}

/// Paleta do recibo: preto/dourado premium do OPPER PRO.
abstract class FinancialReceiptPdfPalette {
  static final dark = PdfColor.fromInt(0xFF0B0B0C);
  static final darkRaised = PdfColor.fromInt(0xFF141416);
  static final gold = PdfColor.fromInt(0xFFD4AF37);
  static final goldSoft = PdfColor.fromInt(0xFFF3E5AB);
  static final paper = PdfColor.fromInt(0xFFFDFBF5);
  static final textPrimary = PdfColor.fromInt(0xFF1A1A1A);
  static final textSecondary = PdfColor.fromInt(0xFF5A5040);
  static final textOnDark = PdfColor.fromInt(0xFFF5F1E6);
  static final border = PdfColor.fromInt(0xFFE3D6A8);
  static final danger = PdfColor.fromInt(0xFF9B1C1C);
}
