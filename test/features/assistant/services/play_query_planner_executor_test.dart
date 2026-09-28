import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/providers/play_query_planner_provider.dart';
import 'package:eventpro/features/agenda/assistant/agenda_assistant_read_adapter.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/assistant/services/local_play_query_planner_executor.dart';
import 'package:eventpro/features/clients/assistant/client_assistant_read_adapter.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/providers/client_repository_provider.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  final caps = AssistantCapabilities.localPlayUi();

  LocalPlayQueryPlannerExecutor executorWith({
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
    return LocalPlayQueryPlannerExecutor(
      port: LocalPlayModuleQueryService(gateway: gateway),
    );
  }

  group('C3 LocalPlayQueryPlannerExecutor + PlayModuleQueryPort', () {
    test('executa plano de agenda e retorna resultados estruturados', () async {
      final executor = executorWith(
        blocks: [block(id: 'b1', start: DateTime(2026, 8, 29, 14))],
        quotes: [quoteWithEvent(id: 'q1', date: DateTime(2026, 8, 30))],
      );

      final execution = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Quais são meus compromissos de amanhã?',
          intentTypeName: 'checkSchedule',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 30)),
          capabilities: caps,
        ),
        capabilities: caps,
      );

      expect(execution.executed, isTrue);
      expect(execution.sequence, ['agenda']);
      final agenda = execution.results[PlayModule.agenda.name];
      expect(agenda, isNotNull);
      expect(agenda!.kind, PlayModuleQueryResultKind.found);
      expect(agenda.records, hasLength(1));
      expect(agenda.records.single.displayName, 'Evento q1');
    });

    test('executa plano multi-módulo (agenda + quote) sem expor ids', () async {
      final executor = executorWith(
        blocks: [block(id: 'b1', start: DateTime(2026, 8, 29, 14))],
        quotes: [quoteWithEvent(id: 'q1', date: DateTime(2026, 8, 29))],
      );

      final execution = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Como está meu evento de sábado?',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
        capabilities: caps,
      );

      expect(execution.executed, isTrue);
      expect(execution.sequence, ['agenda', 'quote']);
      expect(execution.results, hasLength(2));
      for (final entry in execution.results.entries) {
        expect(entry.value.kind, PlayModuleQueryResultKind.found);
      }
      // PLAY records never expose the ERP id at record level; agenda records
      // also never expose it as an attribute.
      final agenda = execution.results[PlayModule.agenda.name]!;
      for (final record in agenda.records) {
        expect(record.attributes.containsKey('id'), isFalse);
      }
      expect(execution.totalFoundRecords, greaterThan(0));
    });

    test('plano com capability desabilitada não executa consultas', () async {
      final executor = executorWith(
        quotes: [quoteWithEvent(id: 'q1', date: DateTime(2026, 9, 10))],
      );

      final restricted = caps.copyWith(canExecuteStructuredQuoteRead: false);
      final execution = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Quais orçamentos tenho para setembro?',
          intentTypeName: 'readQuote',
          dateResolution: PlayDateResolution.window(
            from: DateTime(2026, 9, 1),
            to: DateTime(2026, 9, 30),
          ),
          capabilities: restricted,
        ),
        capabilities: restricted,
      );

      expect(execution.executed, isFalse);
      expect(execution.results, isEmpty);
      expect(
        execution.plan.disabledCapabilities,
        contains(AssistantReadCapabilities.structuredQuoteRead),
      );
    });

    test('intenção ambígua preserva contexto sem executar', () async {
      final executor = executorWith();

      final execution = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Como está meu evento?',
          intentTypeName: 'unknown',
          capabilities: caps,
        ),
        capabilities: caps,
      );

      expect(execution.executed, isFalse);
      expect(execution.plan.needsClarification, isTrue);
      expect(execution.plan.clarificationReason, isNotNull);
      expect(execution.toDeterministicMap()['executed'], isFalse);
    });

    test('resultado é determinístico (mesma entrada, mesmo map)', () async {
      final executor = executorWith(
        blocks: [block(id: 'b1', start: DateTime(2026, 8, 29, 14))],
      );

      final a = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Como está meu evento de sábado?',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
        capabilities: caps,
      );
      final b = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Como está meu evento de sábado?',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
        capabilities: caps,
      );

      expect(a.toDeterministicMap(), b.toDeterministicMap());
    });
  });

  group('C3 playQueryPlannerExecutorProvider composição raiz', () {
    test('compõe o executor sobre a porta multi-módulo real', () async {
      final container = ProviderContainer(
        overrides: [
          clientRepositoryProvider.overrideWithValue(
            FakeClientRepository(
              initialClients: [client(id: 'c1', name: 'Acme Eventos')],
            ),
          ),
          quoteRepositoryProvider.overrideWithValue(
            FakeQuoteRepository(
              initialQuotes: [
                quoteWithEvent(id: 'q1', date: DateTime(2026, 8, 30)),
              ],
            ),
          ),
          agendaBlockRepositoryProvider.overrideWithValue(
            FakeAgendaBlockRepository(
              initialBlocks: [block(id: 'b1', start: DateTime(2026, 8, 30))],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      final executor = container.read(playQueryPlannerExecutorProvider);
      final execution = await executor.execute(
        input: PlayQueryPlannerInput(
          sourceText: 'Como está meu evento de sábado?',
          intentTypeName: 'unknown',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 30)),
          capabilities: caps,
        ),
        capabilities: caps,
      );

      expect(execution.executed, isTrue);
      expect(execution.sequence, ['agenda', 'quote']);
      final agenda = execution.results[PlayModule.agenda.name];
      expect(agenda!.records.map((r) => r.displayName), contains('Evento q1'));
    });
  });
}
