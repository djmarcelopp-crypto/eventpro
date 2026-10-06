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

    test('RC-FIX-003 expose event/item allowlist attributes', () async {
      await repository.insert(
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
}
