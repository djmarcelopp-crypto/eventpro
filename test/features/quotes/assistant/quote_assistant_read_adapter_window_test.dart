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
  group('C2 QuoteAssistantReadAdapter janela de data do evento', () {
    final now = DateTime.utc(2026, 7, 19, 15);
    late FakeQuoteRepository repository;
    late QuoteAssistantReadAdapter adapter;

    setUp(() async {
      repository = FakeQuoteRepository(
        initialQuotes: [
          sampleQuoteDraft(id: 'q-in', status: QuoteStatus.sent).copyWith(
            eventSnapshot: QuoteEventSnapshot(
              name: 'Casamento Sábado',
              date: DateTime(2026, 8, 29),
            ),
          ),
          sampleQuoteDraft(id: 'q-in2', status: QuoteStatus.approved).copyWith(
            eventSnapshot: QuoteEventSnapshot(
              name: 'Festa Domingo',
              date: DateTime(2026, 8, 30),
            ),
          ),
          sampleQuoteDraft(id: 'q-out', status: QuoteStatus.sent).copyWith(
            eventSnapshot: QuoteEventSnapshot(
              name: 'Evento Setembro',
              date: DateTime(2026, 9, 12),
            ),
          ),
          // CP-2 — evento de três dias, de 07 a 09/11/2026.
          sampleQuoteDraft(id: 'q-multi', status: QuoteStatus.approved).copyWith(
            eventSnapshot: QuoteEventSnapshot(
              name: 'Festival 07 a 09/11',
              date: DateTime(2026, 11, 7),
              endDate: DateTime(2026, 11, 9),
            ),
          ),
          sampleQuoteDraft(
            id: 'q-nodate',
            status: QuoteStatus.sent,
          ).copyWith(eventSnapshot: QuoteEventSnapshot(name: 'Sem data')),
        ],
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
        id: 'rq-w-1',
        requestId: 'req-w-1',
        module: AssistantReadModules.quote,
        filters: filters,
        sorting: const [
          AssistantReadSort(field: 'createdAt', ascending: false),
        ],
        pagination: AssistantReadPagination(offset: 0, limit: limit),
      );
    }

    test('filtro from/to seleciona orçamentos com evento na janela', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'from',
              operator: 'gte',
              value: '2026-08-29',
            ),
            AssistantReadFilter(
              field: 'to',
              operator: 'lte',
              value: '2026-08-30',
            ),
          ],
        ),
      );

      expect(result.records, hasLength(2));
      expect(result.records.map((r) => r.id).toSet(), {'q-in', 'q-in2'});
    });

    test('orçamento sem data não entra em janela', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'from',
              operator: 'gte',
              value: '2026-08-01',
            ),
            AssistantReadFilter(
              field: 'to',
              operator: 'lte',
              value: '2026-08-31',
            ),
          ],
        ),
      );
      expect(result.records.map((r) => r.id), isNot(contains('q-nodate')));
    });

    test('janela vazia retorna resultado vazio', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'from',
              operator: 'gte',
              value: '2027-01-01',
            ),
            AssistantReadFilter(
              field: 'to',
              operator: 'lte',
              value: '2027-01-31',
            ),
          ],
        ),
      );
      expect(result.isEmpty, isTrue);
    });

    // CP-2 — a janela casa por INTERSEÇÃO com a faixa do evento, não por
    // igualdade com a data inicial. Antes, um evento de 07 a 09/11 era
    // invisível em qualquer busca que não fosse pelo dia 07.
    group('evento multi-dia', () {
      Future<List<String>> idsInWindow(String from, String to) async {
        final result = await adapter.execute(
          query(
            filters: [
              AssistantReadFilter(field: 'from', operator: 'gte', value: from),
              AssistantReadFilter(field: 'to', operator: 'lte', value: to),
            ],
          ),
        );
        return result.records.map((r) => r.id).toList();
      }

      test('encontrado ao buscar um dia do MEIO da faixa', () async {
        expect(await idsInWindow('2026-11-08', '2026-11-08'), ['q-multi']);
      });

      test('encontrado ao buscar o ÚLTIMO dia da faixa', () async {
        expect(await idsInWindow('2026-11-09', '2026-11-09'), ['q-multi']);
      });

      test('encontrado ao buscar uma janela que só toca a faixa', () async {
        expect(await idsInWindow('2026-11-01', '2026-11-07'), ['q-multi']);
      });

      test('não é encontrado depois do término da faixa', () async {
        expect(await idsInWindow('2026-11-10', '2026-11-30'), isEmpty);
      });

      test('não é encontrado antes do início da faixa', () async {
        expect(await idsInWindow('2026-10-01', '2026-11-06'), isEmpty);
      });

      test('evento de um dia continua casando apenas o próprio dia', () async {
        expect(
          await idsInWindow('2026-08-30', '2026-08-30'),
          contains('q-in2'),
        );
        expect(await idsInWindow('2026-08-31', '2026-08-31'), isEmpty);
      });
    });
  });
}
