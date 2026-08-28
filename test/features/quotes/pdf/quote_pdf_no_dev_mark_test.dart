import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';

import '../../contracts/pdf/pdf_text_extractor.dart';
import 'quote_pdf_test_helpers.dart';

/// Proteção de regressão: nenhum PDF comercial/operacional de produção pode
/// conter marca de desenvolvimento (RASCUNHO/DRAFT/DEMO/PREVIEW/TESTE). A
/// validação é feita no conteúdo textual extraído do PDF gerado.
const _devMarks = ['RASCUNHO', 'DRAFT', 'DEMO', 'PREVIEW', 'TESTE'];

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

void main() {
  group('PDF de produção nunca exibe marcas de desenvolvimento', () {
    late QuotePdfGeneratorService generator;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
      generator = const QuotePdfGeneratorService();
    });

    for (final backgroundType in QuotePdfBackgroundType.values) {
      for (final status in [
        QuoteStatus.draft,
        QuoteStatus.sent,
        QuoteStatus.approved,
      ]) {
        test(
          '${backgroundType.label} / ${status.name}: texto do PDF sem marcas '
          'de desenvolvimento',
          () async {
            final data = buildSamplePdfDocumentData(status: status);

            final bytes = await generator.generate(
              data: data,
              fonts: fonts,
              backgroundType: backgroundType,
            );

            expect(bytes, isNotEmpty);
            expect(hasPdfSignature(bytes), isTrue);

            final text = _compact(extractPdfText(bytes)).toUpperCase();
            for (final mark in _devMarks) {
              expect(
                text,
                isNot(contains(mark)),
                reason: 'a marca "$mark" não pode aparecer no PDF',
              );
            }
          },
        );
      }
    }

    test('orçamento em rascunho é documento final: sem marca d\'água, sem '
        'coluna/rótulo de status, com conteúdo comercial preservado', () async {
      final data = buildSamplePdfDocumentData(status: QuoteStatus.draft);

      expect(data.statusOverlay.watermarkText, isNull);
      expect(data.statusOverlay.badgeText, isNull);
      expect(data.statusLabel, isEmpty);

      final bytes = await generator.generate(data: data, fonts: fonts);

      expect(hasPdfSignature(bytes), isTrue);

      final text = _compact(extractPdfText(bytes)).toUpperCase();

        expect(text, isNot(contains('RASCUNHO')));
        expect(text, isNot(contains('STATUS')));
        expect(text, isNot(contains('DRAFT')));

        // O conteúdo comercial continua íntegro no documento limpo.
        expect(text, contains('ORÇAMENTO'));
        expect(text, contains('AÇÃOBENEFICENTE'));
    });

    test('orçamento enviado mantém badge comercial ENVIADO', () async {
      final data = buildSamplePdfDocumentData(status: QuoteStatus.sent);
      expect(data.statusOverlay.badgeText, 'ENVIADO');

      final bytes = await generator.generate(data: data, fonts: fonts);

      expect(hasPdfSignature(bytes), isTrue);
      final text = _compact(extractPdfText(bytes)).toUpperCase();
      expect(text, contains('ENVIADO'));
    });

    test('orçamento aprovado mantém badge comercial APROVADO', () async {
      final data = buildSamplePdfDocumentData(status: QuoteStatus.approved);
      expect(data.statusOverlay.badgeText, 'APROVADO');

      final bytes = await generator.generate(data: data, fonts: fonts);

      expect(hasPdfSignature(bytes), isTrue);
      final text = _compact(extractPdfText(bytes)).toUpperCase();
      expect(text, contains('APROVADO'));
    });
  });
}
