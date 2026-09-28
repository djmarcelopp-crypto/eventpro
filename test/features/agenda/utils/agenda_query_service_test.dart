import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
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
    title: 'Bloqueio $id',
    start: start,
    end: start.add(const Duration(hours: 3)),
    createdAt: start,
    updatedAt: start,
  );
}

Quote quoteWithEvent({
  required String id,
  required DateTime date,
  QuoteStatus status = QuoteStatus.approved,
}) {
  return sampleQuoteDraft(id: id, status: status).copyWith(
    eventSnapshot: QuoteEventSnapshot(name: 'Evento $id', date: date),
  );
}

void main() {
  group('AgendaQueryService', () {
    late FakeAgendaBlockRepository blocks;
    late FakeQuoteRepository quotes;
    late AgendaQueryService service;

    setUp(() async {
      blocks = FakeAgendaBlockRepository(
        initialBlocks: [
          block(id: 'b-in', start: DateTime(2026, 8, 29, 14)),
          block(id: 'b-out', start: DateTime(2026, 8, 10, 9)),
        ],
      );
      quotes = FakeQuoteRepository(
        initialQuotes: [
          quoteWithEvent(id: 'q-confirmed', date: DateTime(2026, 8, 30)),
          quoteWithEvent(
            id: 'q-rejected',
            date: DateTime(2026, 8, 29),
            status: QuoteStatus.rejected,
          ),
        ],
      );
      service = AgendaQueryService(blocks, quotes);
    });

    test('janela de datas filtra ocupações por sobreposição', () async {
      final page = await service.queryWindow(
        from: DateTime(2026, 8, 29),
        to: DateTime(2026, 8, 30),
        offset: 0,
        limit: 10,
      );

      final titles = page.items.map((o) => o.title).toList();
      expect(titles, containsAll(['Bloqueio b-in', 'Evento q-confirmed']));
      expect(titles.any((t) => t == 'Bloqueio b-out'), isFalse);
      expect(titles.any((t) => t == 'Evento q-rejected'), isFalse);
      expect(page.totalMatched, 2);
    });

    test(
      'sem janela retorna todas as ocupações ordenadas por início',
      () async {
        final page = await service.queryWindow(offset: 0, limit: 10);

        expect(page.totalMatched, 3);
        expect(page.items.first.title, 'Bloqueio b-out');
      },
    );

    test('pagina corretamente', () async {
      final first = await service.queryWindow(offset: 0, limit: 1);
      final second = await service.queryWindow(offset: 1, limit: 1);

      expect(first.items, hasLength(1));
      expect(second.items, hasLength(1));
      expect(first.items.single.title, isNot(second.items.single.title));
    });

    test('respeita o limite de varredura (scanCapped)', () async {
      final capped = AgendaQueryService(blocks, quotes, maxScan: 1);
      final page = await capped.queryWindow(offset: 0, limit: 10);

      expect(page.scanCapped, isTrue);
      expect(page.scannedCount, 1);
    });
  });
}
