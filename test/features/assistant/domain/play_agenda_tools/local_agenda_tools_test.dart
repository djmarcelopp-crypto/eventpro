import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';

AgendaBlock block(String id, String title, DateTime start, DateTime end) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end,
    createdAt: start,
    updatedAt: start,
  );
}

void main() {
  group('FEATURE-025 LocalAgendaTools', () {
    late FakeAgendaBlockRepository blocks;
    late LocalAgendaTools tools;

    setUp(() {
      blocks = FakeAgendaBlockRepository(
        initialBlocks: [
          block(
            'a',
            'Casamento Silva',
            DateTime(2026, 9, 27, 10),
            DateTime(2026, 9, 27, 12),
          ),
          block(
            'b',
            'Festa Souza',
            DateTime(2026, 9, 27, 21),
            DateTime(2026, 9, 27, 23),
          ),
          // Sobreposto ao bloco b — o conflito real do dia.
          block(
            'd',
            'Show Lima',
            DateTime(2026, 9, 27, 21, 30),
            DateTime(2026, 9, 27, 22, 30),
          ),
          block(
            'c',
            'Reunião equipe',
            DateTime(2026, 9, 28, 9),
            DateTime(2026, 9, 28, 10),
          ),
        ],
      );
      tools = LocalAgendaTools(
        AgendaQueryService(blocks, FakeQuoteRepository()),
      );
    });

    Future<PlayAgendaToolResult> run(
      PlayAgendaToolId toolId, {
      DateTime? date,
      DateTime? windowFrom,
      DateTime? windowTo,
      DateTime? periodStart,
      DateTime? periodEnd,
      String? term,
      DateTime? now,
      bool enabled = true,
    }) {
      return tools.execute(
        request: PlayAgendaToolRequest(
          toolId: toolId,
          date: date,
          windowFrom: windowFrom,
          windowTo: windowTo,
          periodStart: periodStart,
          periodEnd: periodEnd,
          term: term,
          now: now,
        ),
        enabled: enabled,
      );
    }

    test('getEventsByDate devolve as ocupações reais do dia, com horário', () async {
      final result = await run(
        PlayAgendaToolId.getEventsByDate,
        date: DateTime(2026, 9, 27),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.records, hasLength(3));
      expect(
        result.records.map((r) => r.displayName),
        containsAll(['Casamento Silva', 'Festa Souza', 'Show Lima']),
      );
      final first = result.records.first;
      expect(first.attributes['startIso'], '2026-09-27T10:00:00');
      expect(first.attributes['endIso'], '2026-09-27T12:00:00');
    });

    test('getEventsByDate em dia vazio retorna empty, nunca invenção', () async {
      final result = await run(
        PlayAgendaToolId.getEventsByDate,
        date: DateTime(2026, 9, 29),
      );

      expect(result.status, PlayAgendaToolStatus.empty);
      expect(result.records, isEmpty);
      expect(result.totalMatched, 0);
    });

    test('getEventsByDateRange cobre o intervalo inclusivo', () async {
      final result = await run(
        PlayAgendaToolId.getEventsByDateRange,
        windowFrom: DateTime(2026, 9, 27),
        windowTo: DateTime(2026, 9, 28),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.records, hasLength(4));
    });

    test('findEvent localiza por termo, ignorando acento e caixa', () async {
      final result = await run(
        PlayAgendaToolId.findEvent,
        windowFrom: DateTime(2026, 9, 27),
        windowTo: DateTime(2026, 9, 28),
        term: 'reuniao',
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.records.single.displayName, 'Reunião equipe');
    });

    test('findEvent sem termo devolve o PRÓXIMO evento a partir de agora', () async {
      final result = await run(
        PlayAgendaToolId.findEvent,
        windowFrom: DateTime(2026, 9, 27),
        now: DateTime(2026, 9, 27, 12, 30),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.records.single.displayName, 'Festa Souza');
    });

    test('findEvent não devolve evento que já passou', () async {
      final result = await run(
        PlayAgendaToolId.findEvent,
        windowFrom: DateTime(2026, 9, 27),
        now: DateTime(2026, 9, 28),
      );

      // O único compromisso restante é o do dia 28.
      expect(result.records.single.displayName, 'Reunião equipe');
    });

    test('getEventDetails exige um evento identificado', () async {
      final result = await run(PlayAgendaToolId.getEventDetails);

      expect(result.status, PlayAgendaToolStatus.needsClarification);
    });

    test('checkAvailability: dia vazio responde livre com a janela completa', () async {
      final result = await run(
        PlayAgendaToolId.checkAvailability,
        date: DateTime(2026, 9, 29),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.availability!.status, 'free');
      expect(result.availability!.freeIntervals, hasLength(1));
      expect(result.availability!.occupancyCount, 0);
    });

    test('checkAvailability: janela "depois das 20h" reflete a agenda real', () async {
      final result = await run(
        PlayAgendaToolId.checkAvailability,
        date: DateTime(2026, 9, 27),
        periodStart: DateTime(2026, 9, 27, 20),
        periodEnd: DateTime(2026, 9, 28, 0),
      );

      expect(result.availability!.status, 'partial');
      // Livre de 20h às 21h e de 23h à meia-noite.
      expect(result.availability!.freeIntervals, hasLength(2));
      expect(result.availability!.freeIntervals.first.start, DateTime(2026, 9, 27, 20));
    });

    test('checkAvailability: período totalmente ocupado responde busy', () async {
      final result = await run(
        PlayAgendaToolId.checkAvailability,
        date: DateTime(2026, 9, 27),
        periodStart: DateTime(2026, 9, 27, 10),
        periodEnd: DateTime(2026, 9, 27, 12),
      );

      expect(result.availability!.status, 'busy');
      expect(result.availability!.freeIntervals, isEmpty);
    });

    test('checkConflicts encontra o par sobreposto do dia', () async {
      final result = await run(
        PlayAgendaToolId.checkConflicts,
        date: DateTime(2026, 9, 27),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.conflicts, hasLength(1));
      final conflict = result.conflicts.single;
      expect(
        {conflict.firstTitle, conflict.secondTitle},
        {'Festa Souza', 'Show Lima'},
      );
    });

    test('checkConflicts em dia sem sobreposição retorna empty', () async {
      final result = await run(
        PlayAgendaToolId.checkConflicts,
        date: DateTime(2026, 9, 28),
      );

      expect(result.status, PlayAgendaToolStatus.empty);
      expect(result.conflicts, isEmpty);
    });

    test('falha de leitura nunca vira agenda vazia (silenciosa)', () async {
      blocks.shouldFailOnNextOperation = true;

      final result = await run(
        PlayAgendaToolId.getEventsByDate,
        date: DateTime(2026, 9, 27),
      );

      expect(result.status, PlayAgendaToolStatus.failed);
      expect(result.isFailure, isTrue);
      expect(result.failureMessage, isNotNull);
    });

    test('capability desabilitada não consulta nada', () async {
      final result = await run(
        PlayAgendaToolId.getEventsByDate,
        date: DateTime(2026, 9, 27),
        enabled: false,
      );

      expect(result.status, PlayAgendaToolStatus.failed);
      expect(result.records, isEmpty);
    });

    test('declara as 6 tools e é somente leitura', () {
      expect(tools.toolIds(), PlayAgendaToolId.values);
      expect(PlayAgendaToolId.values, hasLength(6));
      for (final id in PlayAgendaToolId.values) {
        expect(id.toDeterministicMap()['readOnly'], isTrue);
      }
    });
  });
}
