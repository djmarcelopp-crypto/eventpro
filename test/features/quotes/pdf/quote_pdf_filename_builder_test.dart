import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_filename_builder.dart';

void main() {
  group('QuotePdfFilenameBuilder', () {
    test('gera nome seguro a partir do número do orçamento', () {
      expect(
        QuotePdfFilenameBuilder.build('ORC-2026-0001'),
        'orcamento_ORC-2026-0001.pdf',
      );
    });

    test('remove caracteres inválidos e colapsa espaços', () {
      expect(
        QuotePdfFilenameBuilder.build('ORC/2026:0001 teste'),
        'orcamento_ORC 2026 0001 teste.pdf',
      );
    });

    test('prefere "Nome do Evento - Número" quando o evento está presente', () {
      expect(
        QuotePdfFilenameBuilder.build(
          'ORC-2026-0008',
          'Casamento Marcelo e Raiane',
        ),
        'Casamento Marcelo e Raiane - ORC-2026-0008.pdf',
      );
    });

    test('limpa caracteres inválidos no nome do evento mantendo espaços', () {
      expect(
        QuotePdfFilenameBuilder.build(
          'ORC-2026-0008',
          'Casamento  Marcelo  e  Raiane / Festa',
        ),
        'Casamento Marcelo e Raiane Festa - ORC-2026-0008.pdf',
      );
    });

    test('não inclui documentos sensíveis no nome do arquivo', () {
      final filename = QuotePdfFilenameBuilder.build('ORC-2026-0001');

      expect(filename.contains('52998224725'), isFalse);
      expect(filename.contains('pix@'), isFalse);
      expect(filename.contains('Maria'), isFalse);
    });

    test('usa fallback quando número sanitizado fica vazio', () {
      expect(
        QuotePdfFilenameBuilder.build('///'),
        'orcamento_orcamento.pdf',
      );
    });

    test('usa fallback padrão quando nome do evento está em branco', () {
      expect(
        QuotePdfFilenameBuilder.build('ORC-2026-0001', '   '),
        'orcamento_ORC-2026-0001.pdf',
      );
    });
  });
}
