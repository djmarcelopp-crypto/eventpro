import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/services/agenda_tools_query_port.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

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

/// Records what the DJ actually asked the agenda tools.
class _RecordingTools implements PlayAgendaToolPort {
  final requests = <PlayAgendaToolRequest>[];

  @override
  Future<PlayAgendaToolResult> execute({
    required PlayAgendaToolRequest request,
    required bool enabled,
  }) async {
    requests.add(request);
    return PlayAgendaToolResult(
      toolId: request.toolId,
      status: PlayAgendaToolStatus.empty,
    );
  }

  @override
  bool supports(PlayAgendaToolId toolId) => true;

  @override
  List<PlayAgendaToolId> toolIds() => PlayAgendaToolId.values;
}

class _StubDelegate implements PlayModuleQueryPort {
  var calls = 0;

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    calls++;
    return PlayModuleQueryResult(
      module: request.module,
      kind: PlayModuleQueryResultKind.notFound,
    );
  }
}

void main() {
  final caps = AssistantCapabilities.localPlayUi();

  PlayModuleQueryRequest agendaRequest({
    DateTime? windowFrom,
    DateTime? windowTo,
    DateTime? periodStart,
    DateTime? periodEnd,
    PlayAgendaToolId? agendaTool,
  }) {
    return PlayModuleQueryRequest(
      module: PlayModule.agenda,
      windowFrom: windowFrom,
      windowTo: windowTo,
      periodStart: periodStart,
      periodEnd: periodEnd,
      agendaTool: agendaTool,
    );
  }

  group('FEATURE-025 AgendaToolsQueryPort', () {
    test('módulos que não são a agenda continuam no adaptador', () async {
      final delegate = _StubDelegate();
      final port = AgendaToolsQueryPort(
        delegate,
        agendaTools: _RecordingTools(),
      );

      await port.query(
        request: const PlayModuleQueryRequest(module: PlayModule.quote),
        capabilities: caps,
      );

      expect(delegate.calls, 1);
    });

    test('sem tools injetadas nada muda (fallback seguro)', () async {
      final delegate = _StubDelegate();
      final port = AgendaToolsQueryPort(delegate);

      await port.query(
        request: agendaRequest(windowFrom: DateTime(2026, 9, 27)),
        capabilities: caps,
      );

      expect(delegate.calls, 1);
    });

    test('um dia só vira getEventsByDate', () async {
      final tools = _RecordingTools();
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: tools,
      );

      await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 27),
          windowTo: DateTime(2026, 9, 27),
        ),
        capabilities: caps,
      );

      expect(tools.requests.single.toolId, PlayAgendaToolId.getEventsByDate);
    });

    test('janela de vários dias vira getEventsByDateRange', () async {
      final tools = _RecordingTools();
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: tools,
      );

      await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 27),
          windowTo: DateTime(2026, 10, 3),
        ),
        capabilities: caps,
      );

      expect(
        tools.requests.single.toolId,
        PlayAgendaToolId.getEventsByDateRange,
      );
    });

    test('a tool escolhida pelo planner é respeitada e levada com a janela', () async {
      final tools = _RecordingTools();
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: tools,
      );

      await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 27),
          windowTo: DateTime(2026, 9, 27),
          periodStart: DateTime(2026, 9, 27, 20),
          periodEnd: DateTime(2026, 9, 28, 0),
          agendaTool: PlayAgendaToolId.checkAvailability,
        ),
        capabilities: caps,
      );

      final sent = tools.requests.single;
      expect(sent.toolId, PlayAgendaToolId.checkAvailability);
      expect(sent.periodStart, DateTime(2026, 9, 27, 20));
      expect(sent.periodEnd, DateTime(2026, 9, 28, 0));
    });

    test('leitura real da agenda vira records allowlisted (com horário)', () async {
      final blocks = FakeAgendaBlockRepository(
        initialBlocks: [
          block(
            'a',
            'Casamento Silva',
            DateTime(2026, 9, 27, 10),
            DateTime(2026, 9, 27, 12),
          ),
        ],
      );
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(blocks, FakeQuoteRepository()),
        ),
      );

      final result = await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 27),
          windowTo: DateTime(2026, 9, 27),
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.found);
      expect(result.records.single.displayName, 'Casamento Silva');
      expect(
        result.records.single.attributes['startIso'],
        '2026-09-27T10:00:00',
      );
      // Nunca expõe o id do ERP.
      expect(result.records.single.attributes.containsKey('id'), isFalse);
    });

    test('disponibilidade real vira análise no resultado do módulo', () async {
      final blocks = FakeAgendaBlockRepository(
        initialBlocks: [
          block(
            'b',
            'Festa Souza',
            DateTime(2026, 9, 27, 21),
            DateTime(2026, 9, 27, 23),
          ),
        ],
      );
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(blocks, FakeQuoteRepository()),
        ),
      );

      final result = await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 27),
          windowTo: DateTime(2026, 9, 27),
          periodStart: DateTime(2026, 9, 27, 20),
          periodEnd: DateTime(2026, 9, 28, 0),
          agendaTool: PlayAgendaToolId.checkAvailability,
        ),
        capabilities: caps,
      );

      expect(result.analysis, isNotNull);
      expect(result.analysis!.status, 'partial');
      expect(result.analysis!.freeIntervals, hasLength(2));
      expect(result.analysis!.freeIntervals.first.label, '20:00-21:00');
    });

    test('dia livre responde free mesmo sem nenhum record', () async {
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(
            FakeAgendaBlockRepository(),
            FakeQuoteRepository(),
          ),
        ),
      );

      final result = await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 29),
          windowTo: DateTime(2026, 9, 29),
          agendaTool: PlayAgendaToolId.checkAvailability,
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.found);
      expect(result.records, isEmpty);
      expect(result.analysis!.status, 'free');
    });

    test('sem conflitos responde clear', () async {
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(
            FakeAgendaBlockRepository(),
            FakeQuoteRepository(),
          ),
        ),
      );

      final result = await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 29),
          windowTo: DateTime(2026, 9, 29),
          agendaTool: PlayAgendaToolId.checkConflicts,
        ),
        capabilities: caps,
      );

      expect(result.analysis!.status, 'clear');
      expect(result.analysis!.hasConflicts, isFalse);
    });

    test('falha de leitura não se disfarça de agenda vazia', () async {
      final blocks = FakeAgendaBlockRepository()..shouldFailOnNextOperation = true;
      final port = AgendaToolsQueryPort(
        _StubDelegate(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(blocks, FakeQuoteRepository()),
        ),
      );

      final result = await port.query(
        request: agendaRequest(
          windowFrom: DateTime(2026, 9, 27),
          windowTo: DateTime(2026, 9, 27),
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.internalFallback);
      expect(result.failureMessage, isNotNull);
    });
  });
}
