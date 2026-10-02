// BUG #02 — GARANTIAS CONSISTENTES ENTRE OS ESTILOS DO PDF.
//
// O estilo Premium mantinha a seção "Garantias" inteira numa página. Nos
// estilos claros (Básico, Timbrado e Executive) a seção era partida pela
// quebra de página: o título ficava no rodapé de uma página e os cards iam
// para a seguinte, deixando a seção com cara de vazia.
//
// A invariante abaixo vale para os QUATRO estilos e é verificada em vários
// comprimentos de documento, varrendo as fronteiras de paginação — que é
// exatamente onde o defeito aparecia. Sem o `pw.Inseparable` na seção, este
// teste falha nos estilos claros.
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_document_data.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/utils/quote_guarantees.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../contracts/pdf/pdf_text_extractor.dart';
import 'quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

/// Comprimentos de documento que deslocam a seção "Garantias" ao longo das
/// páginas. É essa varredura que garante que a fronteira de paginação seja
/// exercitada, e não um caso que por acaso cai no meio da página.
const _itemCounts = <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12];

void main() {
  late QuotePdfGeneratorService generator;
  late QuotePdfFonts fonts;

  setUpAll(() async {
    fonts = await loadQuotePdfTestFonts();
    generator = const QuotePdfGeneratorService();
  });

  Future<List<String>> pagesOf(
    QuotePdfDocumentData data,
    QuotePdfBackgroundType background,
  ) async {
    final bytes = await generator.generate(
      data: data,
      fonts: fonts,
      backgroundType: background,
    );
    return [for (final page in extractPdfPagesText(bytes)) _compact(page)];
  }

  /// Índice da página que contém o título da seção, ou -1.
  int titlePageOf(List<String> pages) =>
      pages.indexWhere((page) => page.contains(_compact('Garantias')));

  group('PDF do orçamento — Garantias nos quatro estilos', () {
    test('sem garantias próprias, o título e os 5 cards ficam juntos na mesma '
        'página em todos os estilos', () async {
      for (final count in _itemCounts) {
        final data = buildSamplePdfDocumentData(
          items: buildManyQuoteLineItems(count: count),
        );

        for (final background in QuotePdfBackgroundType.values) {
          final pages = await pagesOf(data, background);
          final titlePage = titlePageOf(pages);

          expect(
            titlePage,
            isNot(-1),
            reason: '${background.name}/$count: a seção Garantias sumiu',
          );

          for (final (title, body) in QuoteGuarantees.defaultItems) {
            expect(
              pages[titlePage],
              contains(_compact(title)),
              reason:
                  '${background.name}/$count: "$title" caiu em outra página — '
                  'a seção foi partida pela quebra de página',
            );
            expect(
              pages[titlePage],
              contains(_compact(body)),
              reason:
                  '${background.name}/$count: o corpo de "$title" caiu em '
                  'outra página',
            );
          }
        }
      }
    });

    test('garantias próprias também não são partidas em nenhum estilo', () async {
      const own = 'Gerador reserva no local.\nSeguro incluso.';

      for (final count in _itemCounts) {
        final data = buildSamplePdfDocumentData(
          items: buildManyQuoteLineItems(count: count),
          guarantees: own,
        );

        for (final background in QuotePdfBackgroundType.values) {
          final pages = await pagesOf(data, background);
          final titlePage = titlePageOf(pages);

          expect(
            titlePage,
            isNot(-1),
            reason: '${background.name}/$count: a seção Garantias sumiu',
          );
          expect(
            pages[titlePage],
            contains(_compact('Gerador reserva no local.')),
            reason: '${background.name}/$count: garantia própria em outra página',
          );
          expect(
            pages[titlePage],
            contains(_compact('Seguro incluso.')),
            reason: '${background.name}/$count: garantia própria em outra página',
          );
        }
      }
    });

    test('os quatro estilos usam a MESMA fonte de garantias', () async {
      final data = buildSamplePdfDocumentData();

      for (final background in QuotePdfBackgroundType.values) {
        final pages = await pagesOf(data, background);
        final text = pages.join();

        expect(
          text,
          contains(_compact('Garantias')),
          reason: '${background.name}: seção ausente',
        );
        for (final (title, body) in QuoteGuarantees.defaultItems) {
          expect(
            text,
            contains(_compact(title)),
            reason: '${background.name}: faltou "$title"',
          );
          expect(
            text,
            contains(_compact(body)),
            reason: '${background.name}: faltou o corpo de "$title"',
          );
        }
      }
    });
  });
}
