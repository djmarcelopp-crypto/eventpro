import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../settings/providers/company_logo_services_provider.dart';
import '../../../../settings/providers/company_profile_provider.dart';
import '../services/financial_receipt_pdf_export_service.dart';
import '../services/financial_receipt_pdf_generator_service.dart';
import '../services/financial_receipt_pdf_print_service.dart';
import '../services/financial_receipt_pdf_share_service.dart';
import '../theme/financial_receipt_pdf_font_loader.dart';
import '../theme/financial_receipt_pdf_fonts.dart';

final financialReceiptPdfFontsProvider = FutureProvider<FinancialReceiptPdfFonts>(
  (ref) => FinancialReceiptPdfFontLoader.loadFromAssets(),
);

final financialReceiptPdfGeneratorProvider =
    Provider<FinancialReceiptPdfGenerator>((ref) {
      return const FinancialReceiptPdfGeneratorService();
    });

final financialReceiptPdfExportServiceProvider =
    Provider<FinancialReceiptPdfExportService>((ref) {
      return const PlatformFinancialReceiptPdfExportService();
    });

final financialReceiptPdfShareServiceProvider =
    Provider<FinancialReceiptPdfShareService>((ref) {
      return const PlatformFinancialReceiptPdfShareService();
    });

final financialReceiptPdfPrintServiceProvider =
    Provider<FinancialReceiptPdfPrintService>((ref) {
      return const PlatformFinancialReceiptPdfPrintService();
    });

/// Logo da empresa emissora gravada no cadastro, quando existir.
///
/// O recibo usa SOMENTE a logo real da empresa — nunca uma marca genérica
/// desenhada no lugar de um dado ausente.
final financialReceiptLogoProvider = FutureProvider<Uint8List?>((ref) async {
  final reference = ref.watch(companyProfileProvider)?.logoReference;
  if (reference == null || reference.trim().isEmpty) {
    return null;
  }
  try {
    final bytes = await ref
        .watch(companyLogoStorageProvider)
        .readBytes(reference);
    if (bytes == null || bytes.isEmpty) {
      return null;
    }
    return bytes;
  } catch (_) {
    return null;
  }
});
