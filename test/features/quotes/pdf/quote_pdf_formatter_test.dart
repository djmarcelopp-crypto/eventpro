import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_pix_key_type.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_client_section.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_formatter.dart';

void main() {
  group('QuotePdfFormatter', () {
    test('apresenta o número canônico em formato amigável ao cliente', () {
      expect(
        QuotePdfFormatter.formatClientFacingQuoteNumber('ORC-2026-0007'),
        'ORÇAMENTO 007 - 2026',
      );
      expect(
        QuotePdfFormatter.formatClientFacingQuoteNumber('ORC-2026-0038'),
        'ORÇAMENTO 038 - 2026',
      );
    });

    test('preserva identificadores não canônicos sem inventar numeração', () {
      expect(
        QuotePdfFormatter.formatClientFacingQuoteNumber('  referência livre  '),
        'referência livre',
      );
    });

    test('formata data da proposta com acentos', () {
      expect(
        QuotePdfFormatter.formatProposalDate(DateTime(2026, 7, 13)),
        '13 de julho de 2026',
      );
    });

    test('omite razão social repetida e compacta documentos da empresa', () {
      expect(
        QuotePdfFormatter.formatCompanyLegalLine(
          tradeName: 'DJ Marcelo PP',
          legalName: 'DJ Marcelo PP',
          cnpj: '11.222.333/0001-81',
          stateRegistration: '123456',
        ),
        'CNPJ 11.222.333/0001-81 • IE 123456',
      );
    });

    test('omite telefone duplicado do WhatsApp nos contatos', () {
      final inline = QuotePdfFormatter.formatCompanyContactsInline(
        const QuoteCompanyContact(
          phoneDigits: '67999990000',
          whatsAppDigits: '67999990000',
          email: 'contato@empresa.com',
        ),
      );

      expect(inline, isNotNull);
      expect(inline!.contains('•'), isTrue);
      expect(inline.split('•').length, 2);
    });

    test('constrói link wa.me simples a partir de dígitos do WhatsApp', () {
      expect(
        QuotePdfFormatter.buildWhatsAppLink('(67) 99999-0000'),
        'https://wa.me/5567999990000',
      );
      expect(
        QuotePdfFormatter.buildWhatsAppLink('+5511999990000'),
        'https://wa.me/5511999990000',
      );
      expect(QuotePdfFormatter.buildWhatsAppLink(''), isNull);
      expect(QuotePdfFormatter.buildWhatsAppLink(null), isNull);
    });

    test('constrói link wa.me da ação Ajustar proposta com referência', () {
      final link = QuotePdfFormatter.buildAdjustProposalWhatsAppLink(
        '(67) 99999-0000',
        'ORC-2026-0007',
      );

      expect(link, isNotNull);
      expect(link, startsWith('https://wa.me/5567999990000?text='));
      expect(link, contains(Uri.encodeQueryComponent('ORC-2026-0007')));
      expect(link, contains(Uri.encodeQueryComponent('ajustar')));

      expect(
        QuotePdfFormatter.buildAdjustProposalWhatsAppLink('', 'ORC-2026-0007'),
        isNull,
      );
      expect(
        QuotePdfFormatter.buildAdjustProposalWhatsAppLink(
          null,
          'ORC-2026-0007',
        ),
        isNull,
      );
    });

    test('normaliza link do Instagram a partir de handle, URL e @', () {
      expect(
        QuotePdfFormatter.buildInstagramLink('@djmarcelopp'),
        'https://instagram.com/djmarcelopp',
      );
      expect(
        QuotePdfFormatter.buildInstagramLink(
          'https://instagram.com/djmarcelopp',
        ),
        'https://instagram.com/djmarcelopp',
      );
      expect(
        QuotePdfFormatter.buildInstagramLink(
          'https://www.instagram.com/user_x/',
        ),
        'https://instagram.com/user_x',
      );
      expect(QuotePdfFormatter.buildInstagramLink('   '), isNull);
    });

    test('normaliza link do site adicionando o esquema quando ausente', () {
      expect(
        QuotePdfFormatter.buildWebsiteLink('djmarcelo.com'),
        'https://djmarcelo.com',
      );
      expect(
        QuotePdfFormatter.buildWebsiteLink('https://djmarcelo.com'),
        'https://djmarcelo.com',
      );
      expect(QuotePdfFormatter.buildWebsiteLink(''), isNull);
    });

    test('constrói link mailto a partir do e-mail da empresa', () {
      expect(
        QuotePdfFormatter.buildEmailLink('contato@djmarcelo.com'),
        'mailto:contato@djmarcelo.com',
      );
      expect(QuotePdfFormatter.buildEmailLink(null), isNull);
    });

    test('compõe rodapé com prioridade website → instagram → fallback', () {
      expect(
        QuotePdfFormatter.composeFooterProfessionalText(
          tradeName: 'DJ Marcelo PP',
          website: 'https://djmarcelo.com',
          instagram: '@djmarcelo',
        ),
        'https://djmarcelo.com',
      );

      expect(
        QuotePdfFormatter.composeFooterProfessionalText(
          tradeName: 'DJ Marcelo PP',
          instagram: '@djmarcelo',
        ),
        '@djmarcelo',
      );

      expect(
        QuotePdfFormatter.composeFooterProfessionalText(
          tradeName: 'DJ Marcelo PP',
        ),
        'DJ Marcelo PP · Proposta comercial',
      );
    });

    test('formata chave PIX completa por tipo', () {
      expect(
        QuotePdfFormatter.formatPixKey(
          type: QuotePixKeyType.email,
          key: 'pix@empresa.com',
        ),
        'pix@empresa.com',
      );

      expect(
        QuotePdfFormatter.formatPixKey(
          type: QuotePixKeyType.cpf,
          key: '52998224725',
        ),
        '529.982.247-25',
      );
    });

    test('monta intervalo de horário do evento', () {
      expect(
        QuotePdfFormatter.formatEventTimeRange(
          startTime: '18:00',
          endTime: '23:00',
        ),
        '18:00 – 23:00',
      );
    });

    test('omite valores monetários não positivos', () {
      expect(QuotePdfFormatter.positiveMoneyLabel(0), isNull);
      expect(QuotePdfFormatter.positiveMoneyLabel(10_000), 'R\$ 100,00');
    });

    test('compacta unidades padrão apenas para apresentação do PDF', () {
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Unidade'), 'un.');
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Diária'), 'diária');
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Hora'), 'hora');
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Metro'), 'm');
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Metro quadrado'), 'm²');
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Evento'), 'evento');
      expect(QuotePdfFormatter.formatCompactUnitForPdf('Serviço'), 'serviço');
      expect(
        QuotePdfFormatter.formatCompactUnitForPdf('Pacote premium'),
        'Pacote premium',
      );
    });

    group('clientInfoLines', () {
      test('Pessoa Física: nome sem sufixo de tipo de pessoa', () {
        const client = QuotePdfClientSection(
          typeLabel: 'Pessoa Física',
          name: 'Maria Silva',
          documentLabel: 'CPF',
          documentValue: '529.982.247-25',
        );

        final lines = QuotePdfFormatter.clientInfoLines(client);

        expect(lines.first, 'Maria Silva');
        expect(lines, isNot(contains(contains('Pessoa Física'))));
        expect(lines, contains('CPF: 529.982.247-25'));
      });

      test('Pessoa Jurídica: nome sem sufixo de tipo de pessoa', () {
        const client = QuotePdfClientSection(
          typeLabel: 'Pessoa Jurídica',
          name: 'Festas Premium Eventos LTDA',
          documentLabel: 'CNPJ',
          documentValue: '11.222.333/0001-81',
        );

        final lines = QuotePdfFormatter.clientInfoLines(client);

        expect(lines.first, 'Festas Premium Eventos LTDA');
        expect(lines, isNot(contains(contains('Pessoa Jurídica'))));
        expect(lines, contains('CNPJ: 11.222.333/0001-81'));
      });

      test('sem documento não inclui linha de documento', () {
        const client = QuotePdfClientSection(
          typeLabel: 'Pessoa Física',
          name: 'Maria Silva',
        );

        expect(QuotePdfFormatter.clientInfoLines(client), ['Maria Silva']);
      });

      test(
        'inclui contatos, razão social distinta e endereço quando presentes',
        () {
          const client = QuotePdfClientSection(
            typeLabel: 'Pessoa Jurídica',
            name: 'Festas Premium',
            legalName: 'Festas Premium Eventos LTDA',
            documentLabel: 'CNPJ',
            documentValue: '11.222.333/0001-81',
            contactLines: ['(67) 99999-8888', 'contato@festas.com'],
            address: 'Rua das Flores, 100 • Campo Grande - MS',
          );

          expect(QuotePdfFormatter.clientInfoLines(client), [
            'Festas Premium',
            'CNPJ: 11.222.333/0001-81',
            '(67) 99999-8888 • contato@festas.com',
            'Festas Premium Eventos LTDA',
            'Rua das Flores, 100 • Campo Grande - MS',
          ]);
        },
      );

      test('omite razão social quando idêntica ao nome exibido', () {
        const client = QuotePdfClientSection(
          typeLabel: 'Pessoa Jurídica',
          name: 'Festas Premium Eventos LTDA',
          legalName: 'Festas Premium Eventos LTDA',
        );

        expect(QuotePdfFormatter.clientInfoLines(client), [
          'Festas Premium Eventos LTDA',
        ]);
      });
    });
  });
}
