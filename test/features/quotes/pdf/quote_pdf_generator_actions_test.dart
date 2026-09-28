import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'quote_pdf_test_helpers.dart';

void main() {
  group('QuotePdfGeneratorService — ações reais nos 4 modelos', () {
    late QuotePdfGeneratorService generator;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
      generator = const QuotePdfGeneratorService();
    });

    for (final backgroundType in QuotePdfBackgroundType.values) {
      test(
        'modelo ${backgroundType.label} embute links de ação e contato reais',
        () async {
          final bytes = await generator.generate(
            data: buildSamplePdfDocumentData(
              companySnapshot: fullContactCompanySnapshot(),
            ),
            fonts: fonts,
            backgroundType: backgroundType,
          );

          expect(bytes, isNotEmpty);
          expect(hasPdfSignature(bytes), isTrue);

          final uris = extractPdfLinkUris(bytes);

          // "Aprovar & Confirmar Reserva" e o QR Code usam o mesmo destino de
          // aprovação: link wa.me com a mensagem de aprovação.
          expect(
            uris.where((u) => u.contains('wa.me') && u.contains('aprovar')),
            isNotEmpty,
            reason: '${backgroundType.name}: link de aprovação ausente no PDF',
          );

          // "Ajustar proposta" é uma ação clicável real: link wa.me com a
          // mensagem de negociação referenciando a proposta.
          expect(
            uris.where((u) => u.contains('wa.me') && u.contains('ajustar')),
            isNotEmpty,
            reason: '${backgroundType.name}: link de ajuste ausente no PDF',
          );

          // WhatsApp: link wa.me com o número comercial configurado.
          expect(
            uris.where((u) => u.contains('wa.me/5567988887777')),
            isNotEmpty,
            reason: '${backgroundType.name}: link de WhatsApp ausente no PDF',
          );

          // Instagram: link para o perfil oficial configurado.
          expect(
            uris.where((u) => u.contains('instagram.com/djmarcelopp')),
            isNotEmpty,
            reason: '${backgroundType.name}: link de Instagram ausente no PDF',
          );

          // Site: link para a URL oficial configurada.
          expect(
            uris.where((u) => u.contains('djmarcelo.com')),
            isNotEmpty,
            reason: '${backgroundType.name}: link de site ausente no PDF',
          );

          // E-mail: link mailto com o e-mail comercial configurado.
          expect(
            uris.where((u) => u.contains('mailto:contato@djmarcelo.com')),
            isNotEmpty,
            reason: '${backgroundType.name}: link de e-mail ausente no PDF',
          );

          // Nenhum link fictício ou placeholder deve existir no documento.
          expect(
            uris.where(
              (u) =>
                  u.contains('ficticio') ||
                  u.contains('placeholder') ||
                  u.contains('example.com') ||
                  u.contains('seuemail'),
            ),
            isEmpty,
            reason: '${backgroundType.name}: link fictício encontrado no PDF',
          );
        },
      );
    }

    test(
      'links de aprovação e ajuste compartilham o mesmo canal WhatsApp',
      () async {
        final data = buildSamplePdfDocumentData();
        final companyDigits = data.company.whatsAppDigits;

        final approval = QuotePdfFormatter.buildApprovalWhatsAppLink(
          companyDigits,
        );
        final adjust = QuotePdfFormatter.buildAdjustProposalWhatsAppLink(
          companyDigits,
          data.quoteNumber,
        );

        expect(approval, isNotNull);
        expect(adjust, isNotNull);
        expect(adjust, contains(Uri.encodeQueryComponent(data.quoteNumber)));
      },
    );
  });
}
