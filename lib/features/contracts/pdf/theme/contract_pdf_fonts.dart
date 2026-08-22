import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;

/// Fontes do PDF de contrato: Playfair Display (títulos editoriais) +
/// Inter (corpo e metadados).
class ContractPdfFonts {
  const ContractPdfFonts({
    required this.serif,
    required this.regular,
    required this.semiBold,
  });

  final pw.Font serif;
  final pw.Font regular;
  final pw.Font semiBold;

  static ContractPdfFonts fromByteData({
    required ByteData serifData,
    required ByteData regularData,
    required ByteData semiBoldData,
  }) {
    return ContractPdfFonts(
      serif: pw.Font.ttf(serifData),
      regular: pw.Font.ttf(regularData),
      semiBold: pw.Font.ttf(semiBoldData),
    );
  }
}
