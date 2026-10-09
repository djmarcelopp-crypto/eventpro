// BUG #03 — GARANTIAS LONGAS DERRUBAVAM A GERAÇÃO DO PDF.
//
// A seção "Garantias" é envolta em `pw.Inseparable` para que a quebra de página
// não separe o título dos cards (correção do BUG #02). Só que um bloco
// `Inseparable` é indivisível: quando o texto do orçamento traz muitas linhas de
// garantias, a seção passava da altura de uma página e o `MultiPage` lançava
//
//   PdfException: Widget won't fit into the page as its height (890.1) exceed
//   a page height (777.9). You probably need a SpanningWidget ...
//
// A correção divide os itens em blocos pagináveis de tamanho limitado: cada
// bloco continua inteiro (título + cards), e os blocos seguintes seguem para as
// próximas páginas. Até 16 itens a saída é idêntica à de antes.
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/utils/quote_guarantees.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../contracts/pdf/pdf_text_extractor.dart';
import 'quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

String _manyOwnGuarantees(int lines) => [
  for (var i = 1; i <= lines; i++)
    'GARANTIA-$i: cobertura ampla de equipamentos, equipe e seguranca '
        'operacional para o evento contratado.',
].join('\n');

void main() {
  late QuotePdfGeneratorService generator;
  late QuotePdfFonts fonts;

  setUpAll(() async {
    fonts = await loadQuotePdfTestFonts();
    generator = const QuotePdfGeneratorService();
  });

  Future<List<String>> pagesOf(
    QuotePdfBackgroundType background,
    String guarantees,
  ) async {
    final bytes = await generator.generate(
      data: buildSamplePdfDocumentData(guarantees: guarantees),
      fonts: fonts,
      backgroundType: background,
    );
    return [for (final page in extractPdfPagesText(bytes)) _compact(page)];
  }

  group('BUG #03 — garantias longas não derrubam o PDF', () {
    // 20 linhas já estouravam em produção; 40+ é o número registrado.
    for (final lines in <int>[20, 30, 40, 45, 60]) {
      test('$lines linhas de garantias geram PDF em todos os estilos', () async {
        for (final background in QuotePdfBackgroundType.values) {
          final pages = await pagesOf(background, _manyOwnGuarantees(lines));

          expect(
            pages,
            isNotEmpty,
            reason: '${background.name}/$lines: PDF vazio',
          );

          final all = pages.join();
          expect(
            all,
            contains(_compact('Garantias')),
            reason: '${background.name}/$lines: título da seção sumiu',
          );

          // Nenhuma garantia pode ser perdida ao paginar.
          for (var i = 1; i <= lines; i++) {
            expect(
              all,
              contains(_compact('GARANTIA-$i:')),
              reason: '${background.name}/$lines: a garantia $i desapareceu',
            );
          }
        }
      });
    }

    test('cada linha longa também aparece uma única vez (sem duplicação)', () async {
      const lines = 45;

      for (final background in QuotePdfBackgroundType.values) {
        final pages = await pagesOf(background, _manyOwnGuarantees(lines));
        final all = pages.join();

        for (var i = 1; i <= lines; i++) {
          final token = _compact('GARANTIA-$i:');
          final occurrences = token.allMatches(all).length;
          expect(
            occurrences,
            1,
            reason: '${background.name}: garantia $i repetida/lacrada $occurrences×',
          );
        }
      }
    });
  });

  group('BUG #02 preservado — a seção cabe junta quando é pequena', () {
    test('garantias padrão (5) ficam na MESMA página em todos os estilos', () async {
      for (final background in QuotePdfBackgroundType.values) {
        final pages = await pagesOf(background, '');
        final titlePage = pages.indexWhere(
          (page) => page.contains(_compact('Garantias')),
        );

        expect(titlePage, isNot(-1), reason: '${background.name}: seção sumiu');
        for (final (title, body) in QuoteGuarantees.defaultItems) {
          expect(
            pages[titlePage],
            contains(_compact(title)),
            reason: '${background.name}: "$title" caiu em outra página',
          );
          expect(
            pages[titlePage],
            contains(_compact(body)),
            reason: '${background.name}: o corpo de "$title" caiu em outra página',
          );
        }
      }
    });

    test('até 16 garantias próprias continuam num único bloco', () async {
      final pages = await pagesOf(
        QuotePdfBackgroundType.white,
        _manyOwnGuarantees(16),
      );
      final titlePage = pages.indexWhere(
        (page) => page.contains(_compact('Garantias')),
      );

      expect(titlePage, isNot(-1));
      // As 16 linhas cabem juntas com o título — nada foi para outra página.
      for (var i = 1; i <= 16; i++) {
        expect(
          pages[titlePage],
          contains(_compact('GARANTIA-$i:')),
          reason: 'garantia $i saiu do bloco único',
        );
      }
    });
  });
}
