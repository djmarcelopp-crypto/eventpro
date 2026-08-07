import 'package:eventpro/features/quotes/data/services/quote_company_logo_storage_service.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_logo_loader_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyQuoteCompanyLogoStorage implements QuoteCompanyLogoStorageService {
  @override
  Future<String?> copyFromSettingsLogo({
    required String settingsLogoReference,
    required String quoteId,
    required DateTime timestamp,
  }) async =>
      null;

  @override
  Future<void> deleteCommitted(String? imageReference) async {}

  @override
  Future<Uint8List?> readBytes(String imageReference) async => null;

  @override
  Future<bool> exists(String imageReference) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DefaultQuotePdfLogoLoaderService fallback', () {
    test('usa o asset fallback quando nao ha logo customizada', () async {
      final service = DefaultQuotePdfLogoLoaderService(
        _EmptyQuoteCompanyLogoStorage(),
      );

      final bytes = await service.load(logoReference: null);
      expect(bytes, isNotNull);
      expect(bytes!.isNotEmpty, isTrue);

      final assetBytes =
          (await rootBundle.load(DefaultQuotePdfLogoLoaderService.fallbackAsset))
              .buffer
              .asUint8List();
      expect(bytes.length, assetBytes.length);
    });
  });
}
