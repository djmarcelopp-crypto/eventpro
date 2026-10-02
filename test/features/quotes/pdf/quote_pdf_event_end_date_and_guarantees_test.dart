// CP-1 (v34) — DATA FINAL DO EVENTO e GARANTIAS no PDF do orçamento.
//
// Duas garantias de regressão são testadas aqui:
// 1. evento de um único dia continua renderizando UMA data, exatamente como
//    antes da v34 (nenhum PDF existente muda);
// 2. a seção "Garantias" nunca fica vazia: sem texto do usuário ela mantém os
//    cards padrão, e com texto do usuário ela passa a refletir o orçamento.
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_document_data.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/utils/quote_guarantees.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../contracts/pdf/pdf_text_extractor.dart';
import 'quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

void main() {
  group('PDF do orçamento — data final do evento (v34)', () {
    test('evento de um único dia mantém a data única de sempre', () {
      final data = buildSamplePdfDocumentData(
        eventDate: DateTime(2026, 11, 7),
      );

      expect(data.event!.dateLabel, '7 de novembro de 2026');
      expect(
        data.event!.dateLabel,
        isNot(contains(' a ')),
        reason: 'sem endDate não existe faixa',
      );
    });

    test('evento multi-dia renderiza a faixa 07 a 08/11/2026', () {
      final data = buildSamplePdfDocumentData(
        eventDate: DateTime(2026, 11, 7),
        eventEndDate: DateTime(2026, 11, 8),
      );

      expect(
        data.event!.dateLabel,
        '7 de novembro de 2026 a 8 de novembro de 2026',
      );
    });

    test('data final igual à inicial NÃO gera faixa', () {
      final data = buildSamplePdfDocumentData(
        eventDate: DateTime(2026, 11, 7),
        eventEndDate: DateTime(2026, 11, 7),
      );

      expect(data.event!.dateLabel, '7 de novembro de 2026');
    });
  });

  group('PDF do orçamento — seção Garantias (v34)', () {
    late QuotePdfGeneratorService generator;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
      generator = const QuotePdfGeneratorService();
    });

    Future<String> renderText(QuotePdfDocumentData data) async {
      final bytes = await generator.generate(data: data, fonts: fonts);
      return _compact(extractPdfText(bytes));
    }

    test('sem garantias próprias, mantém os cards padrão', () async {
      final text = await renderText(buildSamplePdfDocumentData());

      expect(text, contains('Garantias'));
      for (final (title, body) in QuoteGuarantees.defaultItems) {
        expect(
          text,
          contains(_compact(title)),
          reason: 'a seção não pode ficar vazia: faltou "$title"',
        );
        expect(
          text,
          contains(_compact(body)),
          reason: 'faltou a descrição de "$title"',
        );
      }
    });

    test('garantias próprias substituem os cards padrão', () async {
      final text = await renderText(
        buildSamplePdfDocumentData(
          guarantees:
              'Equipe com 10 anos de estrada.\nGerador reserva no local.',
        ),
      );

      expect(text, contains('Garantias'));
      expect(text, contains(_compact('Equipe com 10 anos de estrada.')));
      expect(text, contains(_compact('Gerador reserva no local.')));
      for (final (title, body) in QuoteGuarantees.defaultItems) {
        expect(
          text,
          isNot(contains(_compact(body))),
          reason: 'o texto do usuário tem precedência: "$title" não aparece',
        );
      }
    });

    test('linhas vazias do texto do usuário são ignoradas', () async {
      final text = await renderText(
        buildSamplePdfDocumentData(
          guarantees: '\n  \nResponsabilidade civil inclusa.\n\n',
        ),
      );

      expect(text, contains(_compact('Responsabilidade civil inclusa.')));
      expect(text, isNot(contains(_compact('Equipe técnica'))));
    });

    test('garantias em branco caem no padrão (nunca seção vazia)', () async {
      final text = await renderText(
        buildSamplePdfDocumentData(guarantees: '   \n\n  '),
      );

      expect(text, contains(_compact('Equipe técnica')));
      expect(text, contains(_compact('Garantia de execução')));
    });
  });
}
