import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';

/// Regression coverage for the DJ PRO AI **multi-day agenda** defect.
///
/// Defect (documented in `TASKS.md`): an availability/conflict question over a
/// week or a month is answered with status computed from the **first civil day
/// only**. Two compounding causes live in this layer:
///
/// 1. `PlayAgendaToolRequest.resolveInterval()` ignores `windowTo`, collapsing
///    a `windowFrom..windowTo` range into a single civil day.
/// 2. `LocalAgendaTools._analyze` queries `queryWindow(from: day, to: day)` —
///    the first civil day only — and then hands the **full** period to
///    `AgendaAvailabilityAnalyzer`, which therefore never sees the other days.
///
/// These tests encode the *correct* behaviour: they failed with the defect and
/// pass with the fix applied (patch in `docs/tasks/BUG-AGENDA-MULTIDIA.md`,
/// aprovado e aplicado em 09/10/2026).

AgendaBlock _block(String id, String title, DateTime start, DateTime end) {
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
  late FakeAgendaBlockRepository blocks;
  late LocalAgendaTools tools;

  void seed(List<AgendaBlock> initial) {
    blocks = FakeAgendaBlockRepository(initialBlocks: initial);
    tools = LocalAgendaTools(AgendaQueryService(blocks, FakeQuoteRepository()));
  }

  Future<PlayAgendaToolResult> run(
    PlayAgendaToolId toolId, {
    DateTime? date,
    DateTime? windowFrom,
    DateTime? windowTo,
    DateTime? periodStart,
    DateTime? periodEnd,
  }) {
    return tools.execute(
      request: PlayAgendaToolRequest(
        toolId: toolId,
        date: date,
        windowFrom: windowFrom,
        windowTo: windowTo,
        periodStart: periodStart,
        periodEnd: periodEnd,
      ),
      enabled: true,
    );
  }

  group('BUG-AGENDA-MULTIDIA — range multi-dia (semana/mês)', () {
    test('checkAvailability: 1º dia livre + 2º dia ocupado NÃO é "free"', () async {
      seed([
        // Only the SECOND day has anything — the classic "week" question.
        _block(
          'a',
          'Reunião equipe',
          DateTime(2026, 9, 28, 9),
          DateTime(2026, 9, 28, 10),
        ),
      ]);

      final result = await run(
        PlayAgendaToolId.checkAvailability,
        windowFrom: DateTime(2026, 9, 27),
        windowTo: DateTime(2026, 9, 28),
      );

      // The week is NOT free: there is a real commitment on the 2nd day.
      expect(result.availability!.status, isNot('free'));
      expect(result.availability!.occupancyCount, 1);
    });

    test('checkAvailability: conta ocupações de TODOS os dias do intervalo', () async {
      seed([
        _block('a', 'Casamento Silva', DateTime(2026, 9, 27, 10), DateTime(2026, 9, 27, 12)),
        _block('b', 'Reunião equipe', DateTime(2026, 9, 28, 9), DateTime(2026, 9, 28, 10)),
      ]);

      final result = await run(
        PlayAgendaToolId.checkAvailability,
        windowFrom: DateTime(2026, 9, 27),
        windowTo: DateTime(2026, 9, 28),
      );

      expect(result.availability!.occupancyCount, 2);
    });

    test('checkAvailability: janela explícita que cruza a meia-noite vê o dia seguinte', () async {
      seed([
        _block('a', 'Festa Souza', DateTime(2026, 9, 27, 22), DateTime(2026, 9, 27, 23)),
        // Early morning of the NEXT civil day, inside the queried window.
        _block('b', 'Desmontagem', DateTime(2026, 9, 28, 1), DateTime(2026, 9, 28, 2)),
      ]);

      final result = await run(
        PlayAgendaToolId.checkAvailability,
        windowFrom: DateTime(2026, 9, 27),
        periodStart: DateTime(2026, 9, 27, 22),
        periodEnd: DateTime(2026, 9, 28, 2),
      );

      // Both occupancies overlap the 22h→02h window.
      expect(result.availability!.occupancyCount, 2);
    });

    test('checkConflicts: encontra o conflito que só existe no 2º dia', () async {
      seed([
        _block('a', 'Show Lima', DateTime(2026, 9, 28, 21), DateTime(2026, 9, 28, 23)),
        _block('b', 'Encore', DateTime(2026, 9, 28, 21, 30), DateTime(2026, 9, 28, 22, 30)),
      ]);

      final result = await run(
        PlayAgendaToolId.checkConflicts,
        windowFrom: DateTime(2026, 9, 27),
        windowTo: DateTime(2026, 9, 28),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.conflicts, hasLength(1));
      expect(
        {result.conflicts.single.firstTitle, result.conflicts.single.secondTitle},
        {'Show Lima', 'Encore'},
      );
    });
  });

  group('BUG-AGENDA-MULTIDIA — controle (comportamento já correto)', () {
    test('getEventsByDateRange já cobre o intervalo inclusivo de 2 dias', () async {
      seed([
        _block('a', 'Casamento Silva', DateTime(2026, 9, 27, 10), DateTime(2026, 9, 27, 12)),
        _block('b', 'Reunião equipe', DateTime(2026, 9, 28, 9), DateTime(2026, 9, 28, 10)),
      ]);

      final result = await run(
        PlayAgendaToolId.getEventsByDateRange,
        windowFrom: DateTime(2026, 9, 27),
        windowTo: DateTime(2026, 9, 28),
      );

      expect(result.status, PlayAgendaToolStatus.found);
      expect(result.records, hasLength(2));
    });
  });
}
