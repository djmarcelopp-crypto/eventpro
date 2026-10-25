import 'dart:typed_data';

import 'package:eventpro/features/quotes/data/services/quote_company_logo_storage_service.dart';

/// Carrega a logo da empresa emissora para o PDF do contrato.
///
/// Regra da identidade OPPER PRO: a logo exibida no documento é SOMENTE a logo
/// da empresa contratada. Quando não há logo configurada, retorna `null` e o
/// cabeçalho usa a razão social tipograficamente — nunca a marca OPPER PRO.
abstract class ContractPdfLogoLoader {
  static Future<Uint8List?> load({
    required QuoteCompanyLogoStorageService storage,
    required String? logoReference,
  }) async {
    if (logoReference == null || logoReference.isEmpty) return null;
    try {
      final bytes = await storage.readBytes(logoReference);
      return bytes;
    } catch (_) {
      return null;
    }
  }
}
