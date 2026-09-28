import 'package:eventpro/features/agenda/assistant/agenda_assistant_read_adapter.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import '../../quotes/quotes_test_helpers.dart';
import '../fakes/fake_agenda_block_repository.dart';

AgendaBlock block({required String id, required DateTime start}) {
  return AgendaBlock(
    id: id,
    title: 'Montagem $id',
    start: start,
    end: start.add(const Duration(hours: 4)),
    createdAt: start,
    updatedAt: start,
    notes: 'Montagem 07:00',
  );
}

Quote quoteWithEvent({required String id, required DateTime date}) {
  return sampleQuoteDraft(id: id, status: QuoteStatus.approved).copyWith(
    eventSnapshot: QuoteEventSnapshot(name: 'Evento $id', date: date),
  );
}

void main() {
  group('AI-008 CP-C AgendaAssistantReadAdapter', () {
    final now = DateTime.utc(2026, 7, 19, 15);
    late FakeAgendaBlockRepository blocks;
    late FakeQuoteRepository quotes;
    late AgendaAssistantReadAdapter adapter;

    setUp(() {
      blocks = FakeAgendaBlockRepository(
        initialBlocks: [block(id: 'blk-a', start: DateTime(2026, 8, 29, 7))],
      );
      quotes = FakeQuoteRepository(
        initialQuotes: [quoteWithEvent(id: 'q-a', date: DateTime(2026, 8, 30))],
      );
      adapter = AgendaAssistantReadAdapter(
        AgendaQueryService(blocks, quotes),
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );
    });

    AssistantReadQuery query({
      List<AssistantReadFilter> filters = const [],
      int limit = 10,
    }) {
      return AssistantReadQuery(
        id: 'rq-ag-1',
        requestId: 'req-ag-1',
        module: AssistantReadModules.agenda,
        filters: filters,
        pagination: AssistantReadPagination(offset: 0, limit: limit),
      );
    }

    test('filtra por janela from/to e expõe allowlist de atributos', () async {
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
      expect(result.metadata.source, AssistantModuleDataSource.test);

      final blockRecord = result.records.firstWhere(
        (r) => r.id == 'block-blk-a',
      );
      expect(blockRecord.displayName, 'Montagem blk-a');
      expect(blockRecord.attributes['kind'], 'block');
      expect(blockRecord.attributes['notes'], 'Montagem 07:00');
      // FEATURE-025 — horário preservado: sem ele o assistente não consegue
      // responder "que horas começa/termina".
      expect(blockRecord.attributes['startIso'], '2026-08-29T07:00:00');

      final quoteRecord = result.records.firstWhere((r) => r.id == 'quote-q-a');
      expect(quoteRecord.attributes['kind'], 'confirmed');
      expect(quoteRecord.attributes['startIso'], '2026-08-30T00:00:00');
      expect(quoteRecord.attributes['endIso'], '2026-08-30T23:59:00');

      // Nunca expõe sourceQuoteId/sourceBlockId.
      expect(blockRecord.attributes.containsKey('sourceBlockId'), isFalse);
      expect(quoteRecord.attributes.containsKey('sourceQuoteId'), isFalse);
    });

    test('janela fora do período retorna vazio', () async {
      final result = await adapter.execute(
        query(
          filters: const [
            AssistantReadFilter(
              field: 'from',
              operator: 'gte',
              value: '2026-09-01',
            ),
            AssistantReadFilter(
              field: 'to',
              operator: 'lte',
              value: '2026-09-30',
            ),
          ],
        ),
      );
      expect(result.isEmpty, isTrue);
    });

    test('sem filtros retorna todas as ocupações', () async {
      final result = await adapter.execute(query());
      expect(result.records, hasLength(2));
    });
  });
}
