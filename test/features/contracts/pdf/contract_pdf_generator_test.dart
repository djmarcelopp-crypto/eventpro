import 'dart:convert';
import 'dart:typed_data';

import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/settings/data/repositories/company_profile_repository.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_company_logo_storage_service.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../settings/fakes/fake_company_profile_repository.dart';
import '../fakes/fake_contract_clause_repository.dart';
import 'pdf_text_extractor.dart';

Future<ContractPdfFonts> _loadTestFonts() {
  return ContractPdfFontLoader.loadFromProjectFiles(
    serifPath: 'assets/fonts/PlayfairDisplay.ttf',
    regularPath: 'assets/fonts/Inter-Regular.ttf',
    semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
  );
}

Quote _buildRealQuote({int itemCount = 1}) {
  final now = DateTime(2026, 7, 13, 10);
  return Quote(
    id: 'quote-1',
    number: 'ORC-2026-0016',
    status: QuoteStatus.approved,
    responsibleName: 'Marcelo PP',
    paymentTerms: '50% de sinal na reserva e saldo em até 30 dias após o evento.',
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.company,
      displayName: 'Marcelo PP Produções',
      document: '11222333000181',
      whatsApp: '67988887777',
      email: 'comercial@marcelopp.com.br',
      addressSummary: 'Rua das Flores, 100 • Campo Grande - MS',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Festa Corporativa Anual',
      type: 'Corporativo',
      date: DateTime(2026, 9, 20),
      startTime: '18:00',
      endTime: '23:00',
      venueName: 'Espaço Garden',
      addressSummary: 'Av. Central, 500 • Campo Grande - MS',
      guestCount: 120,
    ),
    items: [
      for (var i = 1; i <= itemCount; i++)
        QuoteLineItem(
          catalogItemId: 'item-$i',
          name: 'Pacote premium $i',
          unit: 'Evento',
          quantity: 1,
          unitPriceCents: 890000,
          lineTotalCents: 890000,
        ),
    ],
    subtotalCents: 890000 * itemCount,
    discountCents: 0,
    freightCents: 0,
    totalCents: 890000 * itemCount,
    companySnapshot: QuoteCompanySnapshot(
      identification: const QuoteCompanyIdentification(
        tradeName: 'DJ Marcelo PP',
        legalName: 'Marcelo PP Festas LTDA',
        cnpjDigits: '11222333000181',
      ),
      contact: const QuoteCompanyContact(
        whatsAppDigits: '67988887777',
        email: 'contato@djmarcelo.com',
      ),
      address: const QuoteCompanyAddress(
        street: 'Rua Example',
        number: '100',
        city: 'Campo Grande',
        state: 'MS',
      ),
      legalRepresentative: const QuoteCompanyLegalRepresentative(
        fullName: 'Marcelo PP',
        role: 'Sócio',
      ),
      captureStatus: QuoteCompanyCaptureStatus.configured,
      capturedAt: now,
    ),
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.approved,
        changedAt: now,
      ),
    ],
    createdAt: now,
    updatedAt: now,
    approvedAt: now,
  );
}

Contract _buildRealContract() {
  return Contract(
    id: 'ctr-1',
    quoteId: 'quote-1',
    contractNumber: 'CTR-2026-0001',
    status: ContractStatus.generated,
    generatedAt: DateTime(2026, 7, 14),
    createdAt: DateTime(2026, 7, 14),
    updatedAt: DateTime(2026, 7, 14),
  );
}

ContractPdfGeneratorService _buildGenerator({
  required Quote quote,
  required List<ContractClause> clauses,
  CompanyProfile? profile,
}) {
  return ContractPdfGeneratorService(
    quoteRepository: FakeQuoteRepository(initialQuotes: [quote]),
    clauseRepository: FakeContractClauseRepository(initialClauses: clauses),
    companyProfileRepository: profile == null
        ? const _NullCompanyProfileRepository()
        : FakeCompanyProfileRepository(initialProfile: profile),
    logoStorage: FakeQuoteCompanyLogoStorageService(),
    fontLoader: _loadTestFonts,
  );
}

String _latin1(Uint8List bytes) => latin1.decode(bytes, allowInvalid: true);

String _joinedText(Uint8List bytes) => extractPdfText(bytes);

/// O texto extraído dos streams preserva os glifos mas perde espaços entre
/// palavras (espaçamento por kerning). Comparações usam a forma compacta.
String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

int _pageCount(String content) {
  return RegExp(r'/Type\s*/Page(?!s)').allMatches(content).length;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ContractPdfGeneratorService (dados reais)', () {
    test('gera PDF com assinatura válida e pelo menos uma página', () async {
      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: const [],
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      final bytes = result.bytes!;
      expect(bytes.length, greaterThan(100));
      expect(bytes[0], 0x25);
      expect(bytes[1], 0x50);
      expect(bytes[2], 0x44);
      expect(bytes[3], 0x46);
      expect(_pageCount(_latin1(bytes)), greaterThanOrEqualTo(1));
    });

    test('metadados do PDF contêm o número real do contrato e a empresa real',
        () async {
      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: const [],
      ).generate(_buildRealContract());

      final content = _latin1(result.bytes!);
      // Título do documento = número real do contrato (não genérico).
      expect(content, contains('/Title(Contrato CTR-2026-0001)'));
      // Autor = empresa real dos dados do orçamento.
      expect(content, contains('/Author(DJ Marcelo PP)'));
    });

    test('gera PDF com cláusulas reais sem dados fictícios', () async {
      final clauses = [
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'DA CONTRATAÇÃO',
          content: 'Cláusula real do contrato CTR-2026-0001.',
          createdAt: DateTime(2026, 7, 14),
          updatedAt: DateTime(2026, 7, 14),
        ),
        ContractClause(
          id: 'cl-2',
          contractId: 'ctr-1',
          position: 2,
          title: 'DO PRAZO',
          content: 'Execução conforme orçamento ORC-2026-0016.',
          createdAt: DateTime(2026, 7, 14),
          updatedAt: DateTime(2026, 7, 14),
        ),
      ];

      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      final content = _latin1(result.bytes!);
      // O número real do contrato aparece nos metadados do documento.
      expect(content, contains('CTR-2026-0001'));
      // Dados fictícios de exemplo NÃO devem aparecer.
      expect(content, isNot(contains('Evento Prime')));
    });

    test('cláusulas suficientes geram paginação múltipla', () async {
      final clauses = [
        for (var i = 1; i <= 24; i++)
          ContractClause(
            id: 'cl-$i',
            contractId: 'ctr-1',
            position: i,
            title: 'CLÁUSULA $i',
            content: 'Conteúdo extenso da cláusula $i com responsabilidades, '
                'prazos e condições para ocupar espaço e validar a quebra de '
                'página do documento.',
            createdAt: DateTime(2026, 7, 14),
            updatedAt: DateTime(2026, 7, 14),
          ),
      ];

      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      expect(_pageCount(_latin1(result.bytes!)), greaterThan(1));
    });

    test('gera PDF com itens de serviços do orçamento real', () async {
      final result = await _buildGenerator(
        quote: _buildRealQuote(itemCount: 6),
        clauses: const [],
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      expect(result.bytes, isNotNull);
    });

    test('contrato sem orçamento vinculado ainda gera PDF', () async {
      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: const [],
      ).generate(
        _buildRealContract().copyWith(quoteId: 'quote-missing'),
      );

      expect(result.isSuccess, isTrue);
    });

    test('verification code usa dados reais do contrato', () {
      final code = ContractPdfGeneratorService.verificationCode(
        _buildRealContract(),
      );
      expect(code, contains('CTR-2026-0001'));
      expect(code, contains('ctr-1'));
    });

    test('placeholders das cláusulas são resolvidos com os dados reais', () async {
      final clauses = [
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'DO OBJETO',
          content: 'A CONTRATANTE {{cliente}} contrata a {{contratada}} '
              'para o evento {{evento}} em {{data_evento}} no local '
              '{{local_evento}} pelo valor de {{valor_total}}, referente ao '
              'contrato {{numero_contrato}} e ao orçamento '
              '{{numero_orcamento}}, com {{forma_pagamento}}.',
          createdAt: DateTime(2026, 7, 14),
          updatedAt: DateTime(2026, 7, 14),
        ),
      ];

      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      final text = _joinedText(result.bytes!);
      expect(text, isNot(contains('{{')));
      expect(_compact(text), contains(_compact('Marcelo PP Produ')));
      expect(_compact(text), contains(_compact('DJ Marcelo PP')));
      expect(_compact(text), contains(_compact('Festa Corporativa Anual')));
      expect(_compact(text), contains(_compact('20/09/2026')));
      expect(_compact(text), contains(_compact('Espaço Garden')));
      expect(_compact(text), contains(_compact('R\$ 8.900,00')));
      expect(_compact(text), contains(_compact('CTR-2026-0001')));
      expect(_compact(text), contains(_compact('ORC-2026-0016')));
    });

    test('dados ausentes nunca deixam placeholder visível no PDF', () async {
      final clauses = [
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'DO EVENTO',
          content: 'Evento {{evento}} no local {{local_evento}} conforme o '
              'orçamento {{numero_orcamento}} e as condições '
              '{{forma_pagamento}} pactuadas.',
          createdAt: DateTime(2026, 7, 14),
          updatedAt: DateTime(2026, 7, 14),
        ),
      ];

      // Contrato sem orçamento vinculado: todos os dados derivados do quote
      // ficam ausentes. Nenhum placeholder pode vazar para o documento.
      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(
        _buildRealContract().copyWith(quoteId: 'quote-missing'),
      );

      expect(result.isSuccess, isTrue);
      final text = _joinedText(result.bytes!);
      expect(text, isNot(contains('{{')));
      expect(text, isNot(contains('}}')));
    });

    test('conteúdo editado no contrato é o que aparece no PDF', () async {
      final clauses = [
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'DA CONTRATAÇÃO',
          content: 'Versão editada exclusiva deste contrato.',          createdAt: DateTime(2026, 7, 14),
          updatedAt: DateTime(2026, 7, 14),
        ),
      ];

      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      final text = _joinedText(result.bytes!);
      expect(_compact(text), contains(_compact('Versão editada exclusiva deste contrato')));
    });

    test('ordem das cláusulas do editor é preservada no PDF', () async {
      final clauses = [
        for (var i = 1; i <= 5; i++)
          ContractClause(
            id: 'cl-$i',
            contractId: 'ctr-1',
            position: i,
            title: 'CLÁUSULA $i',
            content: 'MARCADOR-DE-ORDEM-$i-UNICO-CONTEUDO',
            createdAt: DateTime(2026, 7, 14),
            updatedAt: DateTime(2026, 7, 14),
          ),
      ];

      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      final text = _joinedText(result.bytes!);
      var lastIndex = -1;
      for (var i = 1; i <= 5; i++) {
        final marker = 'MARCADOR-DE-ORDEM-$i-UNICO-CONTEUDO';
        final index = text.indexOf(marker);
        expect(index, greaterThan(lastIndex), reason: 'ordem quebrada em $i');
        lastIndex = index;
      }
    });

    test('PDF usa as cláusulas persistidas no contrato, não a biblioteca',
        () async {
      // A biblioteca contém uma versão; o contrato possui a versão copiada e
      // editada. O PDF deve refletir apenas a cópia do contrato.
      final clauses = [
        ContractClause(
          id: 'cl-1',
          contractId: 'ctr-1',
          position: 1,
          title: 'DA CONTRATAÇÃO',
          content: 'COPIA-PERSISTIDA-NO-CONTRATO',
          sourceLibraryId: 'lib-1',
          createdAt: DateTime(2026, 7, 14),
          updatedAt: DateTime(2026, 7, 14),
        ),
      ];

      final result = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: clauses,
      ).generate(_buildRealContract());

      expect(result.isSuccess, isTrue);
      final text = _joinedText(result.bytes!);
      expect(text, contains('COPIA-PERSISTIDA-NO-CONTRATO'));
    });

    test('regeneração reflete o estado atual do contrato', () async {
      final generator = _buildGenerator(
        quote: _buildRealQuote(),
        clauses: [
          ContractClause(
            id: 'cl-1',
            contractId: 'ctr-1',
            position: 1,
            title: 'DA CONTRATAÇÃO',
            content: 'PRIMEIRA-VERSAO-DO-CONTEUDO',
            createdAt: DateTime(2026, 7, 14),
            updatedAt: DateTime(2026, 7, 14),
          ),
        ],
      );

      final first = await generator.generate(_buildRealContract());
      expect(_joinedText(first.bytes!), contains('PRIMEIRA-VERSAO-DO-CONTEUDO'));

      // Após edição da cláusula, a nova geração reflete a versão editada.
      final updatedGenerator = _buildGenerator(
        quote: _buildRealQuote(),
        clauses: [
          ContractClause(
            id: 'cl-1',
            contractId: 'ctr-1',
            position: 1,
            title: 'DA CONTRATAÇÃO',
            content: 'SEGUNDA-VERSAO-EDITADA-NO-CONTRATO',
            createdAt: DateTime(2026, 7, 14),
            updatedAt: DateTime(2026, 7, 15),
          ),
        ],
      );
      final second = await updatedGenerator.generate(_buildRealContract());

      expect(second.isSuccess, isTrue);
      final text = _joinedText(second.bytes!);
      expect(text, contains('SEGUNDA-VERSAO-EDITADA-NO-CONTRATO'));
      expect(text, isNot(contains('PRIMEIRA-VERSAO-DO-CONTEUDO')));
    });

    test(
      'numeração das cláusulas é dinâmica e sequencial (1..16, uma de cada)',
      () async {
        const ordinals = [
          'PRIMEIRA',
          'SEGUNDA',
          'TERCEIRA',
          'QUARTA',
          'QUINTA',
          'SEXTA',
          'SÉTIMA',
          'OITAVA',
          'NONA',
          'DÉCIMA',
          'DÉCIMA PRIMEIRA',
          'DÉCIMA SEGUNDA',
          'DÉCIMA TERCEIRA',
          'DÉCIMA QUARTA',
          'DÉCIMA QUINTA',
          'DÉCIMA SEXTA',
        ];
        final clauses = [
          for (var i = 1; i <= ordinals.length; i++)
            ContractClause(
              id: 'cl-$i',
              contractId: 'ctr-1',
              position: i,
              title: 'TITULO $i',
              content: 'Conteúdo da cláusula $i do contrato de testes.',
              createdAt: DateTime(2026, 7, 14),
              updatedAt: DateTime(2026, 7, 14),
            ),
        ];

        final result = await _buildGenerator(
          quote: _buildRealQuote(),
          clauses: clauses,
        ).generate(_buildRealContract());

        expect(result.isSuccess, isTrue);
        final text = _compact(_joinedText(result.bytes!));
        for (final ordinal in ordinals) {
          // O número da cláusula é seguido do travessão do título. Contar o
          // token completo evita que "DÉCIMA" seja contado dentro de
          // "DÉCIMA PRIMEIRA", "DÉCIMA SEGUNDA", etc.
          final token = 'CLÁUSULA${_compact(ordinal)}—';
          expect(
            token.allMatches(text).length,
            1,
            reason: 'esperava exatamente uma CLÁUSULA $ordinal no PDF',
          );
        }
      },
    );

    test('reordenar cláusula faz a numeração acompanhar a nova ordem', () async {
      List<ContractClause> buildClauses(List<String> titles) => [
            for (var i = 0; i < titles.length; i++)
              ContractClause(
                id: 'cl-${i + 1}',
                contractId: 'ctr-1',
                position: i + 1,
                title: titles[i],
                content: 'Conteúdo da cláusula ${titles[i]}.',
                createdAt: DateTime(2026, 7, 14),
                updatedAt: DateTime(2026, 7, 14),
              ),
          ];

      final before = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: buildClauses(const ['TITULO A', 'TITULO B', 'TITULO C']),
      ).generate(_buildRealContract());
      expect(before.isSuccess, isTrue);
      final beforeText = _compact(_joinedText(before.bytes!));
      expect(beforeText, contains('CLÁUSULAPRIMEIRA—TITULOA'));
      expect(beforeText, contains('CLÁUSULASEGUNDA—TITULOB'));

      // Reordenação: TITULO B passa à posição 1 e TITULO A à posição 2.
      final after = await _buildGenerator(
        quote: _buildRealQuote(),
        clauses: buildClauses(const ['TITULO B', 'TITULO A', 'TITULO C']),
      ).generate(_buildRealContract());
      expect(after.isSuccess, isTrue);
      final afterText = _compact(_joinedText(after.bytes!));
      expect(afterText, contains('CLÁUSULAPRIMEIRA—TITULOB'));
      expect(afterText, contains('CLÁUSULASEGUNDA—TITULOA'));
    });

    test(
      'editar o título da cláusula 01 mantém CLÁUSULA PRIMEIRA com novo título',
      () async {
        final result = await _buildGenerator(
          quote: _buildRealQuote(),
          clauses: [
            ContractClause(
              id: 'cl-1',
              contractId: 'ctr-1',
              position: 1,
              title: 'TITULO EDITADO',
              content: 'Conteúdo editado no contrato.',
              editedFromLibrary: true,
              createdAt: DateTime(2026, 7, 14),
              updatedAt: DateTime(2026, 7, 15),
            ),
          ],
        ).generate(_buildRealContract());

        expect(result.isSuccess, isTrue);
        final text = _compact(_joinedText(result.bytes!));
        expect('CLÁUSULAPRIMEIRA'.allMatches(text).length, 1);
        expect(text, contains('CLÁUSULAPRIMEIRA—TITULOEDITADO'));
      },
    );
  });
}

class _NullCompanyProfileRepository implements CompanyProfileRepository {
  const _NullCompanyProfileRepository();

  @override
  Future<CompanyProfile?> get() async => null;

  @override
  Future<void> upsert(CompanyProfile profile) async {}
}
