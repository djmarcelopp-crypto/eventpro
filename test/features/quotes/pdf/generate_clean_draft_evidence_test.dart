import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_logo_loader_service.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_document_builder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../tool/quote_pdf_demo_fixtures.dart';
import '../../contracts/pdf/pdf_text_extractor.dart';
import 'quote_pdf_test_helpers.dart';

/// Evidência visual (Fase 4): gera os PDFs reais de orçamento em produção e
/// valida o texto extraído. Orçamentos em rascunho devem sair como documento
/// FINAL — sem RASCUNHO/DRAFT/DEMO/PREVIEW/TESTE e sem coluna de status.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = 'build/evidence_pdfs';

  Future<Uint8List?> loadEventProLogo() async {
    final bytes = await rootBundle.load(
      DefaultQuotePdfLogoLoaderService.fallbackAsset,
    );
    return bytes.buffer.asUint8List();
  }

  Future<Uint8List> loadIssuerLogo() async {
    final bytes = await rootBundle.load('assets/images/logo_eventpro_v2.png');
    return bytes.buffer.asUint8List();
  }

  Future<void> writeFile(String name, Uint8List bytes) async {
    final output = File('$outDir/$name');
    await output.parent.create(recursive: true);
    await output.writeAsBytes(bytes, flush: true);
  }

  group('Evidência visual — orçamentos de produção sem marca de rascunho', () {
    for (final backgroundType in QuotePdfBackgroundType.values) {
      test(
        'gera ${backgroundType.label} em draft limpo e valida o texto extraído',
        () async {
          final fonts = await loadQuotePdfTestFonts();
          const generator = QuotePdfGeneratorService();
          final eventProLogo = await loadEventProLogo();
          final issuerLogo = await loadIssuerLogo();
          expect(eventProLogo, isNotNull);

          final quote = buildDemoQuote(
            itemCount: 12,
          ).copyWith(status: QuoteStatus.draft);
          final build = QuotePdfDocumentBuilder.build(quote);
          expect(build, isA<QuotePdfBuildSuccess>());

          final data = (build as QuotePdfBuildSuccess).data;
          expect(data.statusOverlay.watermarkText, isNull);
          expect(data.statusOverlay.badgeText, isNull);
          expect(data.statusLabel, isEmpty);

          final bytes = await generator.generate(
            data: data,
            fonts: fonts,
            logoBytes: issuerLogo,
            eventProLogoBytes: eventProLogo,
            backgroundType: backgroundType,
          );
          expect(bytes, isNotEmpty);
          expect(hasPdfSignature(bytes), isTrue);

          await writeFile(
            'orcamento_${backgroundType.name}_draft.pdf',
            bytes,
          );

          final text =
              extractPdfText(bytes)
                  .replaceAll(RegExp(r'\s+'), '')
                  .toUpperCase();
          for (final mark in [
            'RASCUNHO',
            'DRAFT',
            'DEMO',
            'PREVIEW',
            'TESTE',
            'STATUS',
          ]) {
            expect(
              text,
              isNot(contains(mark)),
              reason: 'a marca "$mark" não pode aparecer no PDF',
            );
          }
        },
      );
    }

    test('gera Básico enviado mantendo o badge comercial ENVIADO', () async {
      final fonts = await loadQuotePdfTestFonts();
      const generator = QuotePdfGeneratorService();
      final eventProLogo = await loadEventProLogo();
      final issuerLogo = await loadIssuerLogo();

      final quote = buildDemoQuote(itemCount: 12);
      expect(quote.status, QuoteStatus.sent);

      final build = QuotePdfDocumentBuilder.build(quote);
      expect(build, isA<QuotePdfBuildSuccess>());
      final data = (build as QuotePdfBuildSuccess).data;
      expect(data.statusOverlay.badgeText, 'ENVIADO');

      final bytes = await generator.generate(
        data: data,
        fonts: fonts,
        logoBytes: issuerLogo,
        eventProLogoBytes: eventProLogo,
        backgroundType: QuotePdfBackgroundType.white,
      );

      await writeFile('orcamento_basico_sent.pdf', bytes);

      final text =
          extractPdfText(bytes).replaceAll(RegExp(r'\s+'), '').toUpperCase();
      expect(text, contains('ENVIADO'));
      expect(text, isNot(contains('RASCUNHO')));
    });

    test(
      'gera Premium enviado e valida que o documento não carrega marcas de '
      'desenvolvimento',
      () async {
        final fonts = await loadQuotePdfTestFonts();
        const generator = QuotePdfGeneratorService();
        final eventProLogo = await loadEventProLogo();
        final issuerLogo = await loadIssuerLogo();

        final quote = buildDemoQuote(itemCount: 12);
        final build = QuotePdfDocumentBuilder.build(quote);
        expect(build, isA<QuotePdfBuildSuccess>());
        final data = (build as QuotePdfBuildSuccess).data;
        expect(data.statusOverlay.badgeText, 'ENVIADO');

        final bytes = await generator.generate(
          data: data,
          fonts: fonts,
          logoBytes: issuerLogo,
          eventProLogoBytes: eventProLogo,
          backgroundType: QuotePdfBackgroundType.darkPremium,
        );

        await writeFile('orcamento_premium_sent.pdf', bytes);

        final text =
            extractPdfText(bytes).replaceAll(RegExp(r'\s+'), '').toUpperCase();
        for (final mark in ['RASCUNHO', 'DRAFT', 'DEMO', 'PREVIEW', 'TESTE']) {
          expect(
            text,
            isNot(contains(mark)),
            reason: 'a marca "$mark" não pode aparecer no PDF',
          );
        }
      },
    );
  });
}
