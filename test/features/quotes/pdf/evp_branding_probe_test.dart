import 'dart:io';

import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_logo_loader_service.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../tool/quote_pdf_demo_fixtures.dart';
import 'quote_pdf_test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Uint8List?> loadEventProLogo() async {
    final bytes = await rootBundle.load(
      DefaultQuotePdfLogoLoaderService.fallbackAsset,
    );
    return bytes.buffer.asUint8List();
  }

  Future<Uint8List> loadIssuerLogo() async {
    // Distinct issuer logo (custom company logo from Settings).
    final bytes = await rootBundle.load('assets/images/logo_eventpro_v2.png');
    return bytes.buffer.asUint8List();
  }

  Future<void> writeFile(String name, Uint8List bytes) async {
    final output = File('build/$name');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(bytes, flush: true);
  }

  group('EVP branding — arquitetura oficial (OPPER PRO principal)', () {
    for (final backgroundType in QuotePdfBackgroundType.values) {
      test('gera rendering do template ${backgroundType.name}', () async {
        final fonts = await loadQuotePdfTestFonts();
        const generator = QuotePdfGeneratorService();
        final eventProLogo = await loadEventProLogo();
        final issuerLogo = await loadIssuerLogo();
        expect(eventProLogo, isNotNull);

        final quote = buildDemoQuote(itemCount: 24);
        final build = QuotePdfDocumentBuilder.build(quote);
        expect(build, isA<QuotePdfBuildSuccess>());

        final bytes = await generator.generate(
          data: (build as QuotePdfBuildSuccess).data,
          fonts: fonts,
          logoBytes: issuerLogo,
          eventProLogoBytes: eventProLogo,
          backgroundType: backgroundType,
        );
        expect(bytes, isNotEmpty);
        await writeFile('evp_branding_${backgroundType.name}.pdf', bytes);
      });
    }
  });
}
