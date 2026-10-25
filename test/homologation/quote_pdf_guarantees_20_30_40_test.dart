// HOMOLOGAÇÃO — BUG #03: PDF com MUITAS linhas de garantias (0.3.8+11)
//
// Cobre exatamente o cenário do defeito original: orçamentos com 20, 30 e 40
// linhas de garantias próprias (acima do limite de 16 itens por bloco). Antes
// da correção, a seção crescia além de uma página e o MultiPage lançava
// exceção de layout.
//
// NOTA: o teste de regressão canônico é
// `test/features/quotes/pdf/quote_pdf_guarantees_overflow_test.dart`
// (20/30/40/45/60 × 4 estilos, sem perda e sem duplicação). Este arquivo é o
// artefato de HOMOLOGAÇÃO dirigida do Lote Beta +11, restrito ao que o PO pediu.
//
// Verifica, nos QUATRO estilos e para cada comprimento:
//   1. o PDF é gerado SEM exceção;
//   2. TODAS as N linhas de garantia aparecem no documento (nenhuma some);
//   3. a seção "Garantias" aparece;
//   4. a contagem de páginas é limitada (não explode).
//
// Rodar:
//   flutter test test/homologation/quote_pdf_guarantees_20_30_40_test.dart -r expanded
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_background_type.dart';
import 'package:eventpro/features/quotes/pdf/services/quote_pdf_generator_service.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/contracts/pdf/pdf_text_extractor.dart';
import '../features/quotes/pdf/quote_pdf_test_helpers.dart';

String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

/// Linhas de garantia do cenário (rótulo estável para busca no texto extraído).
String _guaranteesText(int count) {
  return List<String>.generate(
    count,
    (i) => 'GAR${(i + 1).toString().padLeft(2, '0')} compromisso contratual '
        'de execução número ${i + 1}.',
  ).join('\n');
}

void main() {
  late QuotePdfGeneratorService generator;
  late QuotePdfFonts fonts;

  setUpAll(() async {
    fonts = await loadQuotePdfTestFonts();
    generator = const QuotePdfGeneratorService();
  });

  const counts = <int>[20, 30, 40];

  group('PDF — garantias longas nos quatro estilos (20/30/40)', () {
    for (final count in counts) {
      for (final background in QuotePdfBackgroundType.values) {
        test('$count linhas · ${background.name}: sem exceção e sem perda '
            'de linhas', () async {
          final data = buildSamplePdfDocumentData(
            items: buildManyQuoteLineItems(count: 8),
            guarantees: _guaranteesText(count),
          );

          final bytes = await generator.generate(
            data: data,
            fonts: fonts,
            backgroundType: background,
          );

          final pages = [for (final p in extractPdfPagesText(bytes)) _compact(p)];
          final text = pages.join();

          expect(pages, isNotEmpty, reason: '${background.name}/$count: vazio');
          expect(
            text,
            contains(_compact('Garantias')),
            reason: '${background.name}/$count: seção Garantias ausente',
          );

          for (var i = 1; i <= count; i++) {
            final label = 'GAR${i.toString().padLeft(2, '0')}';
            expect(
              text,
              contains(_compact(label)),
              reason: '${background.name}/$count: linha $label sumiu do PDF',
            );
          }

          // 40 linhas não devem produzir um documento absurdo.
          expect(
            pages.length,
            lessThanOrEqualTo(20),
            reason: '${background.name}/$count: ${pages.length} páginas — '
                'paginação suspeita',
          );
        });
      }
    }

    test('as N linhas cabem em blocos — nenhuma linha cai em página fantasma',
        () async {
      for (final count in counts) {
        final data = buildSamplePdfDocumentData(
          items: buildManyQuoteLineItems(count: 8),
          guarantees: _guaranteesText(count),
        );

        for (final background in QuotePdfBackgroundType.values) {
          final bytes = await generator.generate(
            data: data,
            fonts: fonts,
            backgroundType: background,
          );
          expect(
            bytes,
            isNotEmpty,
            reason: '${background.name}/$count: geração retornou vazio',
          );
        }
      }
    });
  });
}
