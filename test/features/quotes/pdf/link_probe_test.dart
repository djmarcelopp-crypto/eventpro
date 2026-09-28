import 'dart:io';

import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'quote_pdf_test_helpers.dart';

void main() {
  group('Probe — gera os 4 PDFs reais com contatos completos', () {
    test('escreve os 4 modelos em build/ para validação manual', () async {
      final fonts = await loadQuotePdfTestFonts();
      const generator = QuotePdfGeneratorService();

      for (final type in QuotePdfBackgroundType.values) {
        final bytes = await generator.generate(
          data: buildSamplePdfDocumentData(
            companySnapshot: fullContactCompanySnapshot(),
          ),
          fonts: fonts,
          backgroundType: type,
        );

        final uris = extractPdfLinkUris(bytes);
        final output = File('build/quote_pdf_links_${type.name}.pdf');
        await output.parent.create(recursive: true);
        await output.writeAsBytes(bytes, flush: true);

        // ignore: avoid_print
        print('${type.name}: ${uris.length} links, ${uris.join(' | ')}');
      }
    });
  });
}
