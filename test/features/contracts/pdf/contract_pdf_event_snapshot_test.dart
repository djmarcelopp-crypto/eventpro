import 'dart:convert';

import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';
import 'package:eventpro/features/contracts/models/contract_event_day_time.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_font_loader.dart';
import 'package:eventpro/features/contracts/pdf/theme/contract_pdf_fonts.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_placeholder_resolver.dart';
import 'package:eventpro/features/contracts/pdf/models/contract_pdf_ready_data.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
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
import '../fakes/fake_contract_clause_repository.dart';
import '../fakes/fake_contract_event_snapshot_repository.dart';
import 'pdf_text_extractor.dart';

/// CP-E — o PDF do contrato consome exclusivamente o `ContractEventSnapshot`.
///
/// Estes testes provam três coisas que o CP-A/CP-C tornaram possíveis:
/// 1. os DADOS DO EVENTO do PDF vêm do snapshot congelado;
/// 2. uma revisão posterior do orçamento NÃO altera o PDF de um contrato já
///    criado (isolamento histórico);
/// 3. `honoreeName` aparece como "ANIVERSARIANTE" e via `{{aniversariante}}`,
///    sem produzir linha vazia quando ausente.

const _contractId = 'ctr-1';

Future<ContractPdfFonts> _loadTestFonts() {
  return ContractPdfFontLoader.loadFromProjectFiles(
    serifPath: 'assets/fonts/PlayfairDisplay.ttf',
    regularPath: 'assets/fonts/Inter-Regular.ttf',
    semiBoldPath: 'assets/fonts/Inter-SemiBold.ttf',
  );
}

Contract _buildContract() {
  return Contract(
    id: _contractId,
    quoteId: 'quote-1',
    contractNumber: 'CTR-2026-0001',
    status: ContractStatus.generated,
    generatedAt: DateTime(2026, 7, 14),
    createdAt: DateTime(2026, 7, 14),
    updatedAt: DateTime(2026, 7, 14),
  );
}

/// Orçamento "vivo" — fonte de dados comerciais e, historicamente, a origem dos
/// dados do evento. Depois do CP-E ele NÃO é mais consultado para o evento.
Quote _buildQuote({
  String eventName = 'Festa Corporativa Anual',
  String? honoreeName,
  int guestCount = 120,
  String venueName = 'Espaço Garden',
}) {
  return Quote(
    id: 'quote-1',
    number: 'ORC-2026-0016',
    status: QuoteStatus.approved,
    responsibleName: 'Marcelo PP',
    paymentTerms: '50% de sinal na reserva e saldo em 30 dias.',
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.company,
      displayName: 'Marcelo PP Produções',
      document: '11222333000181',
      addressSummary: 'Rua das Flores, 100 • Campo Grande - MS',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: eventName,
      type: 'Corporativo',
      date: DateTime(2026, 9, 20),
      startTime: '18:00',
      endTime: '23:00',
      venueName: venueName,
      addressSummary: 'Av. Central, 500 • Campo Grande - MS',
      guestCount: guestCount,
      honoreeName: honoreeName,
    ),
    items: [
      QuoteLineItem(
        catalogItemId: 'item-1',
        name: 'Pacote premium',
        unit: 'Evento',
        quantity: 1,
        unitPriceCents: 890000,
        lineTotalCents: 890000,
      ),
    ],
    subtotalCents: 890000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 890000,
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
      captureStatus: QuoteCompanyCaptureStatus.configured,
      capturedAt: DateTime(2026, 7, 13, 10),
    ),
    revision: 1,
    createdAt: DateTime(2026, 7, 13),
    updatedAt: DateTime(2026, 7, 13),
    statusHistory: const <QuoteStatusHistoryEntry>[],
  );
}

/// Fotografia congelada do evento — a ÚNICA fonte dos dados do evento no PDF.
ContractEventSnapshot _buildSnapshot({
  String name = 'Festa Corporativa Anual',
  String? honoreeName,
  int? guestCount = 120,
  String venueName = 'Espaço Garden',
  DateTime? eventDate,
  DateTime? eventEndDate,
  String startTime = '18:00',
  String endTime = '23:00',
  EventDayTimesMode? dayTimesMode,
  List<ContractEventDayTime> dayTimes = const [],
}) {
  return ContractEventSnapshot(
    contractId: _contractId,
    name: name,
    type: 'Corporativo',
    date: eventDate ?? DateTime(2026, 9, 20),
    endDate: eventEndDate,
    startTime: startTime,
    endTime: endTime,
    venueName: venueName,
    addressSummary: 'Av. Central, 500 • Campo Grande - MS',
    guestCount: guestCount,
    honoreeName: honoreeName,
    dayTimesMode: dayTimesMode,
    dayTimes: dayTimes,
    frozenAt: DateTime(2026, 7, 14),
  );
}

List<ContractClause> _buildClauses({String? content}) {
  return [
    ContractClause(
      id: 'cl-1',
      contractId: _contractId,
      position: 1,
      title: 'DO OBJETO',
      content:
          content ??
          'Evento {{evento}} para {{aniversariante}} no local '
              '{{local_evento}}.',
      createdAt: DateTime(2026, 7, 14),
      updatedAt: DateTime(2026, 7, 14),
    ),
  ];
}

class _NullCompanyProfileRepository implements CompanyProfileRepository {
  const _NullCompanyProfileRepository();

  @override
  Future<CompanyProfile?> get() async => null;

  @override
  Future<void> upsert(CompanyProfile profile) async {}
}

ContractPdfGeneratorService _buildGenerator({
  required Quote quote,
  required FakeContractEventSnapshotRepository eventSnapshotRepository,
  List<ContractClause>? clauses,
  ContractPdfErrorLogger? errorLogger,
}) {
  return ContractPdfGeneratorService(
    quoteRepository: FakeQuoteRepository(initialQuotes: [quote]),
    clauseRepository: FakeContractClauseRepository(
      initialClauses: clauses ?? _buildClauses(),
    ),
    companyProfileRepository: const _NullCompanyProfileRepository(),
    logoStorage: FakeQuoteCompanyLogoStorageService(),
    eventSnapshotRepository: eventSnapshotRepository,
    fontLoader: _loadTestFonts,
    errorLogger: errorLogger,
  );
}

/// O texto extraído dos streams preserva os glifos mas perde espaços entre
/// palavras (espaçamento por kerning) — mesma convenção dos testes existentes:
/// comparar sempre na forma compacta.
String _compact(String value) => value.replaceAll(RegExp(r'\s+'), '');

/// Quantidade de vezes que um trecho aparece no texto compactado.
int _countOf(String text, String needle) =>
    needle.isEmpty ? 0 : text.split(needle).length - 1;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CP-1 — faixa multi-dia no PDF do contrato (snapshot congelado)', () {
    test('cabeçalho DATA mostra a faixa 07/11/2026 a 08/11/2026', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [
          _buildSnapshot(
            eventDate: DateTime(2026, 11, 7),
            eventEndDate: DateTime(2026, 11, 8),
          ),
        ],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
        clauses: _buildClauses(
          content: 'Evento em {{data_evento}} no {{local_evento}}.',
        ),
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));

      expect(text, contains('07/11/2026a08/11/2026'));
      expect(
        _countOf(text, '07/11/2026a08/11/2026'),
        2,
        reason:
            'a faixa aparece no cabeçalho DATA e na cláusula via '
            '{{data_evento}} — as duas em concordância',
      );
      expect(
        _countOf(text, '07/11/2026'),
        2,
        reason:
            'o dia inicial nunca aparece sozinho: em ambas as ocorrências ele '
            'está colado ao final — era exatamente essa a inconsistência com '
            'o orçamento',
      );
      expect(_countOf(text, '08/11/2026'), 2);
    });

    test('fotografia de um único dia mantém a data única (sem faixa)', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(eventDate: DateTime(2026, 11, 7))],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));

      expect(text, contains('07/11/2026'));
      expect(
        text,
        isNot(contains('07/11/2026a')),
        reason: 'sem data final não existe faixa',
      );
    });

    test('data final igual à inicial não gera faixa no contrato', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [
          _buildSnapshot(
            eventDate: DateTime(2026, 11, 7),
            eventEndDate: DateTime(2026, 11, 7),
          ),
        ],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      expect(text, contains('07/11/2026'));
      expect(text, isNot(contains('07/11/2026a')));
    });
  });

  group('CP-E — ANIVERSARIANTE no PDF (snapshot congelado)', () {
    test('honoreeName presente gera a linha ANIVERSARIANTE', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(honoreeName: 'Maria')],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      expect(text, contains('ANIVERSARIANTE'));
      expect(text, contains('Maria'));
    });

    test('honoreeName ausente não imprime linha de aniversariante', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot()],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      // Sem linha vazia e sem rótulo órfão — o layout anterior é preservado.
      expect(text, isNot(contains('ANIVERSARIANTE')));
      expect(text, contains('CONVIDADOS'));
    });

    test('honoreeName só com espaços não imprime linha', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(honoreeName: '   ')],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      expect(text, isNot(contains('ANIVERSARIANTE')));
    });
  });

  group('CP-E — placeholder {{aniversariante}}', () {
    test('resolve para o valor congelado no snapshot', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(honoreeName: 'Maria')],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      expect(text, contains(_compact('para Maria no local')));
      // Nenhuma sintaxe de template visível no documento final.
      expect(text, isNot(contains('{{')));
      expect(text, isNot(contains('}}')));
    });

    test('sem honoreeName o placeholder é removido sem deixar resíduo', () {
      const data = ContractPdfReadyData(
        contractNumber: 'CTR-2026-0001',
        contractStatusLabel: 'Gerado',
        contractNotes: '',
        contractId: _contractId,
        company: ContractPdfParty(displayName: 'DJ Marcelo PP'),
        client: ContractPdfParty(displayName: 'Cliente'),
        event: ContractPdfEventData(
          name: 'Festa Corporativa Anual',
          honoreeName: null,
        ),
        originQuoteNumber: 'ORC-2026-0016',
        quoteRevision: 1,
        totalCents: 890000,
        paymentTerms: null,
        services: [],
        clauses: [],
        verificationCode: 'X',
      );

      final resolved = ContractPdfPlaceholderResolver(
        data: data,
      ).resolve('Evento {{evento}}, aniversariante {{aniversariante}}.');

      expect(resolved, 'Evento Festa Corporativa Anual, aniversariante.');
      expect(resolved, isNot(contains('{{')));
    });
  });

  group('CP-E — isolamento histórico do contrato', () {
    test(
      'revisão do orçamento (Maria → João) não altera o PDF do contrato',
      () async {
        final snapshotRepository = FakeContractEventSnapshotRepository(
          initialSnapshots: [_buildSnapshot(honoreeName: 'Maria')],
        );

        // Contrato criado quando o orçamento dizia "Maria".
        final before = await _buildGenerator(
          quote: _buildQuote(honoreeName: 'Maria'),
          eventSnapshotRepository: snapshotRepository,
        ).generate(_buildContract());

        expect(before.isSuccess, isTrue);
        expect(_compact(extractPdfText(before.bytes!)), contains('Maria'));

        // O orçamento é revisado para "João" (CP-D2) — o snapshot do contrato
        // permanece intocado, por definição.
        final after = await _buildGenerator(
          quote: _buildQuote(honoreeName: 'João'),
          eventSnapshotRepository: snapshotRepository,
        ).generate(_buildContract());

        expect(after.isSuccess, isTrue);
        final text = _compact(extractPdfText(after.bytes!));
        expect(text, contains('Maria'));
        expect(text, isNot(contains('João')));
      },
    );

    test('o PDF usa o ContractEventSnapshot, não o QuoteEventSnapshot vivo', () async {
      final repository = FakeContractEventSnapshotRepository(
        // Snapshot e orçamento divergem em TODOS os campos de evento: se o PDF
        // lesse o orçamento vivo, imprimiria os valores do orçamento.
        initialSnapshots: [
          _buildSnapshot(
            name: 'Evento CONGELADO',
            venueName: 'Local CONGELADO',
            guestCount: 111,
          ),
        ],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(
          eventName: 'Evento VIVO DO ORÇAMENTO',
          venueName: 'Local VIVO DO ORÇAMENTO',
          guestCount: 999,
        ),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      expect(text, contains(_compact('Evento CONGELADO')));
      expect(text, contains(_compact('Local CONGELADO')));
      expect(text, contains(_compact('CONVIDADOS 111')));
      expect(text, isNot(contains(_compact('Evento VIVO DO ORÇAMENTO'))));
      expect(text, isNot(contains(_compact('Local VIVO DO ORÇAMENTO'))));
      expect(text, isNot(contains(_compact('CONVIDADOS 999'))));
    });

    test('os demais dados do evento continuam corretos', () async {
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(honoreeName: 'Maria')],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      for (final expected in [
        'EVENTO Festa Corporativa Anual',
        'TIPO Corporativo',
        'DATA 20/09/2026',
        'HORÁRIO 18:00 às 23:00',
        'LOCAL Espaço Garden • Av. Central, 500',
        'CONVIDADOS 120',
        'ANIVERSARIANTE Maria',
      ]) {
        expect(
          text,
          contains(_compact(expected)),
          reason: 'faltou "$expected" no PDF',
        );
      }
    });
  });

  group('CP-E — fotografia ausente é observável (não mascarada)', () {
    test('contrato sem snapshot falha com erro registrado', () async {
      final loggedErrors = <Object>[];

      // Repositório vazio: o contrato não possui fotografia do evento.
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: FakeContractEventSnapshotRepository(),
        errorLogger: (error, _) => loggedErrors.add(error),
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isFalse);
      expect(result.errorMessage, 'Não foi possível gerar o PDF do contrato.');
      // A causa real NÃO é engolida: chega ao logger injetado.
      expect(loggedErrors, hasLength(1));
      expect(loggedErrors.single, isA<ContractEventSnapshotMissingException>());
      expect(
        loggedErrors.single.toString(),
        contains(_contractId),
        reason: 'o erro deve identificar o contrato afetado',
      );
    });

    test('falha de infraestrutura do repositório propaga para o log', () async {
      final loggedErrors = <Object>[];
      final repository = FakeContractEventSnapshotRepository()
        ..shouldFailOnNextOperation = true;

      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
        errorLogger: (error, _) => loggedErrors.add(error),
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isFalse);
      expect(loggedErrors.single, isA<StateError>());
    });
  });

  group('CP-E — contrato existente (backfill v33) continua funcionando', () {
    test('snapshot com honoreeName null gera PDF normalmente', () async {
      // Cenário real dos contratos CTR-2026-0001..0003: backfill sem
      // honoreeName (o orçamento de origem não tinha o dado).
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(honoreeName: null)],
      );
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: repository,
        clauses: _buildClauses(content: 'Evento {{evento}} em {{local_evento}}.'),
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final text = _compact(extractPdfText(result.bytes!));
      expect(text, contains(_compact('EVENTO Festa Corporativa Anual')));
      expect(text, isNot(contains('ANIVERSARIANTE')));
      expect(text, isNot(contains('{{')));
    });
  });

  group('CP-E — a correção do PdfTooBigPageException foi preservada', () {
    test('tabela de serviços com 22 itens continua paginando', () async {
      // Mesma massa do caso real CTR-2026-0003 (orçamento com 22 itens), que
      // estourava a guarda de 20 páginas do MultiPage quando a tabela era
      // envolvida num Container não divisível.
      final manyItems = [
        for (var i = 1; i <= 22; i++)
          QuoteLineItem(
            catalogItemId: 'item-$i',
            name: 'PAINEL DE LED 3.9 OUTDOOR $i',
            unit: 'Unidade',
            quantity: 1,
            unitPriceCents: 890000,
            lineTotalCents: 890000,
          ),
      ];

      final quote = _buildQuote().copyWith(items: manyItems);
      final repository = FakeContractEventSnapshotRepository(
        initialSnapshots: [_buildSnapshot(honoreeName: 'Maria')],
      );
      final generator = _buildGenerator(
        quote: quote,
        eventSnapshotRepository: repository,
      );

      final result = await generator.generate(_buildContract());

      expect(result.isSuccess, isTrue);
      final bytes = result.bytes!;
      final rawContent = latin1.decode(bytes, allowInvalid: true);
      expect(rawContent, contains('CTR-2026-0001'));
      final pageCount = RegExp(
        r'/Type\s*/Page(?!s)',
      ).allMatches(rawContent).length;
      expect(pageCount, greaterThan(1));

      final text = _compact(extractPdfText(bytes));
      // Os 22 itens estão presentes, na ordem.
      for (var i = 1; i <= 22; i++) {
        expect(text, contains('PAINELDELED3.9OUTDOOR$i'));
      }
      // O cabeçalho da tabela se repete na página de continuação.
      expect(
        _countOf(text, _compact('ITEM DESCRIÇÃO QTD. UNIT. VALOR UNITÁRIO')),
        2,
        reason: 'o cabeçalho deve se repetir quando a tabela atravessa páginas',
      );
      expect(text, contains(_compact('ANIVERSARIANTE Maria')));
    });
  });

  // CP-3.5 — o contrato é o documento ASSINADO. No modo por dia ele enumera
  // TODOS os dias abrangidos, cada um com o horário efetivo: quem assina não
  // deve precisar inferir herança campo a campo para saber a que horas o
  // evento começa no terceiro dia.
  group('CP-3.5 — horários por dia no PDF do contrato', () {
    Future<String> generateText(ContractEventSnapshot snapshot) async {
      final generator = _buildGenerator(
        quote: _buildQuote(),
        eventSnapshotRepository: FakeContractEventSnapshotRepository(
          initialSnapshots: [snapshot],
        ),
        clauses: _buildClauses(
          content: 'Evento em {{data_evento}} no {{local_evento}}.',
        ),
      );

      final result = await generator.generate(_buildContract());
      expect(result.isSuccess, isTrue);
      return _compact(extractPdfText(result.bytes!));
    }

    test('enumera TODOS os dias abrangidos, cada um com o seu horário', () async {
      final text = await generateText(
        _buildSnapshot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [
            ContractEventDayTime(
              date: DateTime(2026, 11, 8),
              startTime: '10:00',
              endTime: '16:00',
            ),
          ],
        ),
      );

      // Três dias abrangidos, três linhas — inclusive o dia do MEIO, que é o
      // que o par global sozinho não descreve.
      expect(text, contains(_compact('07/11 · 09:00 – 18:00')));
      expect(text, contains(_compact('08/11 · 10:00 – 16:00')));
      expect(text, contains(_compact('09/11 · 09:00 – 18:00')));
    });

    test('o dia sem ajuste herda o global CAMPO A CAMPO', () async {
      final text = await generateText(
        _buildSnapshot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [
            ContractEventDayTime(
              date: DateTime(2026, 11, 8),
              startTime: '10:00',
            ),
          ],
        ),
      );

      expect(text, contains(_compact('08/11 · 10:00 – 18:00')));
      expect(text, contains(_compact('07/11 · 09:00 – 18:00')));
    });

    test('o rótulo HORÁRIO aparece UMA vez, não em cada linha', () async {
      final text = await generateText(
        _buildSnapshot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
        ),
      );

      expect(
        _countOf(text, 'HORÁRIO'),
        1,
        reason:
            'as linhas seguintes são continuação da mesma informação; repetir '
            'o rótulo poluiria a tabela',
      );
    });

    test('a virada da meia-noite continua sendo UMA noite por dia', () async {
      final text = await generateText(
        _buildSnapshot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 8),
          startTime: '22:00',
          endTime: '02:00',
          dayTimesMode: EventDayTimesMode.perDay,
        ),
      );

      // Cada dia tem a SUA noite: 22:00 → 02:00 do dia seguinte, e não um
      // intervalo que varre os dois dias.
      expect(text, contains(_compact('07/11 · 22:00 – 02:00')));
      expect(text, contains(_compact('08/11 · 22:00 – 02:00')));
    });

    test('o contínuo permanece com a linha única de sempre', () async {
      final text = await generateText(
        _buildSnapshot(
          eventDate: DateTime(2026, 11, 7),
          eventEndDate: DateTime(2026, 11, 9),
          startTime: '18:00',
          endTime: '23:00',
        ),
      );

      expect(text, contains(_compact('18:00 às 23:00')));
      expect(
        text,
        isNot(contains(_compact('07/11 · 18:00'))),
        reason: 'sem modo por dia, nenhum dia é enumerado — legado intacto',
      );
    });
  });
}
