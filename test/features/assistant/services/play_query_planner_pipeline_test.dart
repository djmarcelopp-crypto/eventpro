import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/assistant/agenda_assistant_read_adapter.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/clients/assistant/client_assistant_read_adapter.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';

import '../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../clients/fakes/fake_client_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';
import '../../quotes/quotes_test_helpers.dart';

Client client({required String id, required String name}) {
  return Client.fromForm(
    id: id,
    type: ClientType.company,
    name: name,
    createdAt: DateTime(2026, 5, 1),
  );
}

AgendaBlock block({required String id, required DateTime start}) {
  return AgendaBlock(
    id: id,
    title: 'Montagem $id',
    start: start,
    end: start.add(const Duration(hours: 3)),
    createdAt: start,
    updatedAt: start,
  );
}

Quote quoteWithEvent({required String id, required DateTime date}) {
  return sampleQuoteDraft(id: id, status: QuoteStatus.approved).copyWith(
    eventSnapshot: QuoteEventSnapshot(name: 'Evento $id', date: date),
  );
}

void main() {
  final now = DateTime.utc(2026, 7, 23, 20); // Thursday.
  DateTime clock() => now;

  LocalPlayModuleQueryService modulePort({
    List<Client>? clients,
    List<AgendaBlock>? blocks,
    List<Quote>? quotes,
  }) {
    final gateway = LocalAssistantReadGateway(
      quoteAdapter: QuoteAssistantReadAdapter(
        QuoteQueryService(FakeQuoteRepository(initialQuotes: quotes)),
      ),
      additionalAdapters: {
        AssistantReadModules.client: ClientAssistantReadAdapter(
          ClientQueryService(FakeClientRepository(initialClients: clients)),
        ),
        AssistantReadModules.agenda: AgendaAssistantReadAdapter(
          AgendaQueryService(
            FakeAgendaBlockRepository(initialBlocks: blocks),
            FakeQuoteRepository(initialQuotes: quotes),
          ),
        ),
      },
    );
    return LocalPlayModuleQueryService(gateway: gateway);
  }

  group('AI Orchestrator C3 — query planner in PLAY pipeline', () {
    test('capability off → no planner VM and no execution', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayQueryPlanner: false,
      );
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort(),
        clock: clock,
      ).process('Como está meu evento de sábado?');

      expect(result.queryPlanner, isNull);
      expect(result.queryPlannerExecution, isNull);
    });

    test('plans and executes agenda for a resolved single date', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayQueryPlannerDebug: true,
      );
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort(
          blocks: [block(id: 'b1', start: DateTime(2026, 7, 25, 14))],
        ),
        clock: clock,
      ).process('Quais são meus compromissos de sábado?');

      final execution = result.queryPlannerExecution;
      expect(execution, isNotNull);
      expect(execution!.executed, isTrue);
      expect(execution.sequence, ['agenda']);
      final agenda = execution.results[PlayModule.agenda.name];
      expect(agenda, isNotNull);
      expect(agenda!.kind, PlayModuleQueryResultKind.found);
      expect(agenda.records, isNotEmpty);

      final vm = result.queryPlanner;
      expect(vm, isNotNull);
      expect(vm!.moduleIds, contains(PlayModule.agenda.name));
    });

    test('ambiguous intent never executes and keeps context', () async {
      final caps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayQueryPlannerDebug: true,
      );
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort(),
        clock: clock,
      ).process('Como está meu evento?');

      final execution = result.queryPlannerExecution;
      expect(execution, isNotNull);
      expect(execution!.executed, isFalse);
      expect(execution.results, isEmpty);
      expect(execution.plan.needsClarification, isTrue);

      final vm = result.queryPlanner;
      expect(vm, isNotNull);
      expect(vm!.kind, 'needsClarification');
      expect(vm.moduleIds, isEmpty);
    });

    test('read-only: pipeline and plan never alter ERP', () async {
      final result = await PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        moduleQueryPort: modulePort(),
        clock: clock,
      ).process('Como está meu evento de sábado?');

      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expect(
        result.queryPlannerExecution!.plan.kind,
        PlayQueryPlannerKind.query,
      );
    });
  });
}
