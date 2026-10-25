import 'dart:convert';

import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/models/assistant_read_sort.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_quote_repository.dart';
import '../quotes_test_helpers.dart';

void main() {
  group('AI-008 CP-B QuoteAssistantReadAdapter', () {
    final now = DateTime.utc(2026, 7, 19, 15);
    late FakeQuoteRepository repository;
    late QuoteAssistantReadAdapter adapter;

    setUp(() async {
      repository = FakeQuoteRepository();
      adapter = QuoteAssistantReadAdapter(
        QuoteQueryService(repository),
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );

      await repository.insert(
        sampleQuoteDraft(
          id: 'q-draft',
          status: QuoteStatus.draft,
          createdAt: DateTime(2026, 7, 1),
        ),
      );
      await repository.insert(
        sampleQuoteDraft(
          id: 'q-sent',
          status: QuoteStatus.sent,
          createdAt: DateTime(2026, 7, 2),
        ),
      );
      await repository.insert(
        sampleQuoteDraft(
          id: 'q-old',
          status: QuoteStatus.approved,
          createdAt: DateTime(2026, 6, 1),
        ),
      );
    });

    AssistantReadQuery query({
      List<AssistantReadFilter> filters = const [],
      int limit = 10,
      int offset = 0,
      bool ascending = false,
    }) {
      return AssistantReadQuery(
        id: 'rq-1',
        requestId: 'req-1',
        module: AssistantReadModules.quote,
        filters: filters,
        sorting: [AssistantReadSort(field: 'createdAt', ascending: ascending)],
        pagination: AssistantReadPagination(offset: offset, limit: limit),
      );
    }

    test('por id / por número / por status / recentes paginados', () async {
      final byId = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'id', operator: 'eq', value: 'q-sent'),
          ],
        ),
      );
      expect(byId.isSingle, isTrue);
      expect(byId.records.single.id, 'q-sent');

      final all = await repository.listAll();
      final number = all.firstWhere((q) => q.id == 'q-draft').number;
      final byNumber = await adapter.execute(
        query(
          filters: [
            AssistantReadFilter(field: 'number', operator: 'eq', value: number),
          ],
        ),
      );
      expect(byNumber.isSingle, isTrue);
      expect(byNumber.records.single.id, 'q-draft');

      final byStatus = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'draft',
            ),
          ],
        ),
      );
      expect(
        byStatus.records.every((r) => r.attributes['status'] == 'draft'),
        isTrue,
      );

      final recent = await adapter.execute(query(limit: 2));
      expect(recent.records, hasLength(2));
      expect(recent.records.first.id, 'q-sent');
      expect(recent.metadata.pagination.limit, 2);
      expect(recent.metadata.source, AssistantModuleDataSource.test);
    });

    test('resultado vazio e paginação obrigatória', () async {
      final empty = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(field: 'id', operator: 'eq', value: 'missing'),
          ],
        ),
      );
      expect(empty.isEmpty, isTrue);

      final page = await adapter.execute(query(offset: 1, limit: 1));
      expect(page.records, hasLength(1));
      expect(page.metadata.totalMatched, 3);
    });

    test('RC-FIX-003 expose event/item allowlist attributes', () async {      await repository.insert(
        sampleQuoteDraft(
          id: 'q-attrs',
          createdAt: DateTime(2026, 3, 1),
          items: [
            sampleLineItem(name: 'Item A', quantity: 2),
            sampleLineItem(name: 'Item B', quantity: 1.5),
          ],
        ).copyWith(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Evento X',
            type: 'Corporativo',
            date: DateTime(2026, 10, 10),
          ),
          validUntil: DateTime(2026, 9, 1),
        ),
      );
      final all = await repository.listAll();
      final quote = all.firstWhere((q) => q.id == 'q-attrs');
      final byNumber = await adapter.execute(
        query(
          filters: [
            AssistantReadFilter(
              field: 'number',
              operator: 'eq',
              value: quote.number,
            ),
          ],
        ),
      );
      final attrs = byNumber.records.single.attributes;
      expect(attrs['eventName'], 'Evento X');
      expect(attrs['eventType'], 'Corporativo');
      expect(attrs['eventDateIso'], startsWith('2026-10-10'));
      expect(attrs['validUntilIso'], startsWith('2026-09-01'));
      expect(attrs['item0Name'], 'Item A');
      expect(attrs['item0Quantity'], '2');
      expect(attrs['item1Name'], 'Item B');
      expect(attrs['item1Quantity'], '1.5');
      expect(attrs.containsKey('item2Name'), isFalse);
    });

    // FASE 4D — o valor do orçamento precisa chegar ao modelo para perguntas
    // analíticas ("qual desses tem o maior valor?"). Ele sai cru (centavos) para
    // comparação numérica e formatado para a resposta, sem o modelo converter
    // unidade. Nenhum preço de ITEM é exposto — a allowlist continua igual.
    test('FASE 4D expõe o valor real em centavos e formatado', () async {
      await repository.insert(
        sampleQuoteDraft(id: 'q-value').copyWith(totalCents: 450000),
      );
      final all = await repository.listAll();
      final quote = all.firstWhere((q) => q.id == 'q-value');

      final byNumber = await adapter.execute(
        query(
          filters: [
            AssistantReadFilter(
              field: 'number',
              operator: 'eq',
              value: quote.number,
            ),
          ],
        ),
      );

      final attrs = byNumber.records.single.attributes;
      expect(attrs['totalCents'], '450000');
      expect(attrs['totalBRL'], 'R\$ 4.500,00');
      // A comparação numérica é o que decide "maior valor"; o cru precisa ser
      // interpretável como inteiro.
      expect(int.tryParse(attrs['totalCents']!), 450000);
    });

    test('FASE 4D valores de magnitudes diferentes comparam como número',
        () async {
      await repository.insert(
        sampleQuoteDraft(id: 'q-low').copyWith(totalCents: 98000),
      );
      await repository.insert(
        sampleQuoteDraft(id: 'q-high').copyWith(totalCents: 1200000),
      );
      final all = await repository.listAll();

      Future<Map<String, String>> attrsOf(String id) async {
        final quote = all.firstWhere((q) => q.id == id);
        final result = await adapter.execute(
          query(
            filters: [
              AssistantReadFilter(
                field: 'number',
                operator: 'eq',
                value: quote.number,
              ),
            ],
          ),
        );
        return result.records.single.attributes;
      }

      final low = await attrsOf('q-low');
      final high = await attrsOf('q-high');

      // Como NÚMERO o maior é o de R$ 12.000,00 — ao contrário do que a
      // comparação textual diria ("98000" > "1200000"). É por isso que a
      // descrição da ferramenta manda comparar `totalCents` como inteiro.
      expect(
        int.parse(high['totalCents']!) > int.parse(low['totalCents']!),
        isTrue,
      );
      expect(low['totalBRL'], 'R\$ 980,00');
      expect(high['totalBRL'], 'R\$ 12.000,00');
    });
  });

  // OMO-1 — o agente precisa dos preços unitários reais para repetir um
  // orçamento. Antes, o adapter publicava no máximo 5 itens, só nome e
  // quantidade, e nenhum valor de linha: era impossível recuperar os preços.
  group('OMO-1 preços de item', () {
    final now = DateTime.utc(2026, 10, 16, 12);
    late FakeQuoteRepository repository;
    late QuoteAssistantReadAdapter adapter;

    setUp(() {
      repository = FakeQuoteRepository(
        initialQuotes: [sampleQuote006(createdAt: DateTime(2026, 8, 1))],
      );
      adapter = QuoteAssistantReadAdapter(
        QuoteQueryService(repository),
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );
    });

    AssistantReadQuery query({
      List<AssistantReadFilter> filters = const [],
      int limit = 10,
    }) {
      return AssistantReadQuery(
        id: 'rq-omo-1',
        requestId: 'req-omo-1',
        module: AssistantReadModules.quote,
        filters: filters,
        pagination: AssistantReadPagination(limit: limit),
      );
    }

    Future<Map<String, String>> attributesByExactNumber() async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'number',
              operator: 'eq',
              value: 'ORC-2026-0006',
            ),
          ],
        ),
      );
      return result.records.single.attributes;
    }

    test('consulta por número devolve os 8 itens com preço unitário', () async {
      final attrs = await attributesByExactNumber();

      expect(attrs['itemsCount'], '8');
      // Sem teto silencioso: os oito itens chegam, não apenas cinco.
      expect(attrs.containsKey('itemsTruncated'), isFalse);

      final items = (jsonDecode(attrs['itemsSummary']!) as List)
          .cast<Map<String, Object?>>();
      expect(items, hasLength(8));

      const expected = <String, (num, int, int)>{
        'DJ': (1, 40000, 40000),
        'KIT ILUMINAÇÃO CÊNICA': (1, 100000, 100000),
        'KIT PAINEL DE LED P3.9 2X3': (1, 190000, 190000),
        'PRATICÁVEL': (4, 20000, 80000),
        'PAR LED 18X15': (10, 5000, 50000),
        'RIDER BANDA SIMPLIFICADO': (1, 300000, 300000),
        'STROOBO 1000w': (6, 10000, 60000),
        'MOVING HEAD 9R': (6, 10000, 60000),
      };
      for (final item in items) {
        final tuple = expected[item['name']];
        expect(tuple, isNotNull, reason: 'item inesperado: ${item['name']}');
        expect(item['quantity'], tuple!.$1);
        expect(item['unitPriceCents'], tuple.$2);
        expect(item['lineTotalCents'], tuple.$3);
        expect(item['unit'], isNotEmpty);
      }
    });

    test('explica o total: subtotal, desconto e soma dos itens', () async {
      final attrs = await attributesByExactNumber();

      expect(attrs['itemsSubtotalCents'], '880000');
      expect(attrs['subtotalCents'], '880000');
      expect(attrs['subtotalBRL'], 'R\$ 8.800,00');
      expect(attrs['discountCents'], '280000');
      expect(attrs['discountBRL'], 'R\$ 2.800,00');
      expect(attrs['freightCents'], '0');
      expect(attrs['totalCents'], '600000');
      expect(attrs['totalBRL'], 'R\$ 6.000,00');

      // A conta fecha exatamente como `create_quote` calcula.
      expect(
        int.parse(attrs['subtotalCents']!) -
            int.parse(attrs['discountCents']!) +
            int.parse(attrs['freightCents']!),
        int.parse(attrs['totalCents']!),
      );
    });

    test('mantém a projeção legada de 5 itens para o resumo determinístico',
        () async {
      final attrs = await attributesByExactNumber();

      // `PlayQuoteSummaryProjection` lê exatamente estes cinco slots.
      expect(attrs['item0Name'], 'DJ');
      expect(attrs['item0Quantity'], '1');
      expect(attrs['item4Name'], 'PAR LED 18X15');
      expect(attrs['item4Quantity'], '10');
      expect(attrs.containsKey('item5Name'), isFalse);
    });

    test('listagem continua leve: sem detalhe de linha', () async {
      final listing = await adapter.execute(query());
      final attrs = listing.records.single.attributes;

      // Buscar por lista não é "abrir um orçamento": o detalhamento de linha
      // (que multiplica o prompt por orçamento) fica de fora de propósito.
      expect(attrs.containsKey('itemsSummary'), isFalse);
      expect(attrs['itemsCount'], '8');
      expect(attrs['discountCents'], '280000');
      expect(attrs['totalCents'], '600000');
    });
  });
}
