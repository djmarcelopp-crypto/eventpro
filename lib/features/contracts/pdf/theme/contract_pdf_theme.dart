import 'package:pdf/pdf.dart';

/// Identidade visual do PDF de contrato — MASTER REFERENCE do PO.
///
/// Papel off-white, grafite, dourado discreto, linhas finas, tipografia
/// elegante e bastante respiro. O contrato deve parecer um documento jurídico
/// premium, nunca um CRUD.
class ContractPdfTheme {
  const ContractPdfTheme._();

  static const PdfColor paper = PdfColor.fromInt(0xFFF9F7F2);
  static const PdfColor ink = PdfColor.fromInt(0xFF23262B);
  static const PdfColor inkMuted = PdfColor.fromInt(0xFF5A5F68);
  static const PdfColor gold = PdfColor.fromInt(0xFFB8962E);
  static const PdfColor goldLight = PdfColor.fromInt(0xFFF0E9D8);
  static const PdfColor hairline = PdfColor.fromInt(0xFFE3DDD0);
  static const PdfColor white = PdfColor.fromInt(0xFFFFFFFF);
  static const PdfColor graphite = PdfColor.fromInt(0xFF2E3238);

  static const double pagePadding = 44;

  /// Compartilhado com o app (AppColors.primary / success para consistência).
  static const PdfColor success = PdfColor.fromInt(0xFF2E7D5B);
}
