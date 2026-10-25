import 'package:flutter/services.dart';

import '../../data/services/quote_company_logo_storage_service.dart';
import 'quote_pdf_logo_loader.dart';

abstract class QuotePdfLogoLoaderService {
  /// Loads the issuer/company custom logo. Falls back to the official
  /// OPPER PRO identity only when there is no custom logo configured.
  Future<Uint8List?> load({required String? logoReference});

  /// Loads only the issuer/company custom logo (no OPPER PRO fallback). Used
  /// when the issuer logo is meant to be shown strictly as a secondary element.
  Future<Uint8List?> loadIssuerOnly({required String? logoReference});

  /// Loads the official OPPER PRO identity logo, regardless of any custom
  /// issuer logo. This is always the primary identity of a quote document;
  /// a custom company logo (if any) is shown only as a secondary element.
  Future<Uint8List?> loadEventProOfficial();
}

class DefaultQuotePdfLogoLoaderService implements QuotePdfLogoLoaderService {
  const DefaultQuotePdfLogoLoaderService(this._storage);

  final QuoteCompanyLogoStorageService _storage;

  /// Asset fallback used when the company has no custom logo stored. This is
  /// the official OPPER PRO wordmark (transparent RGBA, wide proportion).
  /// BoxFit.contain is handled by the generator so proportions are preserved.
  static const String fallbackAsset =
      'assets/branding/opper_pro/opper_pro_wordmark.png';

  @override
  Future<Uint8List?> load({required String? logoReference}) async {
    final loaded = await QuotePdfLogoLoader.load(
      storage: _storage,
      logoReference: logoReference,
    );
    if (loaded != null) {
      return loaded;
    }
    try {
      final bytes = await rootBundle.load(fallbackAsset);
      return bytes.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List?> loadIssuerOnly({required String? logoReference}) async {
    final loaded = await QuotePdfLogoLoader.load(
      storage: _storage,
      logoReference: logoReference,
    );
    if (loaded != null) {
      return loaded;
    }
    return null;
  }

  @override
  Future<Uint8List?> loadEventProOfficial() async {
    try {
      final bytes = await rootBundle.load(fallbackAsset);
      return bytes.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}
