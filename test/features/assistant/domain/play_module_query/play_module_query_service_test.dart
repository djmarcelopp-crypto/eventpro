import 'package:eventpro/app/providers/play_module_query_provider.dart';
import 'package:eventpro/features/agenda/assistant/agenda_assistant_read_adapter.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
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
import 'package:flutter_test/flutter_test.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../clients/fakes/fake_client_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';
import '../../../quotes/quotes_test_helpers.dart';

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
  group('C2 LocalPlayModuleQueryService', () {
    final caps = AssistantCapabilities.localPlayUi();

    LocalPlayModuleQueryService serviceWithClients({List<Client>? clients}) {
      final gateway = LocalAssistantReadGateway(
        additionalAdapters: {
          AssistantReadModules.client: ClientAssistantReadAdapter(
            ClientQueryService(FakeClientRepository(initialClients: clients)),
          ),
        },
      );
      return LocalPlayModuleQueryService(gateway: gateway);
    }

    test('capability desabilitada retorna capabilityDisabled', () async {
      final service = serviceWithClients(
        clients: [client(id: 'c1', name: 'Ana')],
      );

      final result = await service.query(
        request: PlayModuleQueryRequest(module: PlayModule.client),
        capabilities: const AssistantCapabilities(),
      );

      expect(result.kind, PlayModuleQueryResultKind.capabilityDisabled);
      expect(result.isFound, isFalse);
    });

    test('módulo sem adapter retorna internalFallback', () async {
      final service = serviceWithClients();

      final result = await service.query(
        request: PlayModuleQueryRequest(module: PlayModule.agenda),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.internalFallback);
    });

    test('paginação inválida retorna invalidRequest', () async {
      final service = serviceWithClients();

      final result = await service.query(
        request: const PlayModuleQueryRequest(
          module: PlayModule.client,
          pagination: AssistantReadPagination(offset: 0, limit: 0),
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.invalidRequest);
    });

    test('consulta clientes reais retorna found sem expor id', () async {
      final service = serviceWithClients(
        clients: [
          client(id: 'c-ana', name: 'Ana Souza'),
          client(id: 'c-bia', name: 'Bia Lima'),
        ],
      );

      final result = await service.query(
        request: PlayModuleQueryRequest(
          module: PlayModule.client,
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'ana',
            ),
          ],
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.found);
      expect(result.records, hasLength(1));
      expect(result.records.single.displayName, 'Ana Souza');
      expect(result.records.single.attributes.containsKey('id'), isFalse);
    });

    test('sem matches retorna notFound', () async {
      final service = serviceWithClients(
        clients: [client(id: 'c1', name: 'Ana')],
      );

      final result = await service.query(
        request: PlayModuleQueryRequest(
          module: PlayModule.client,
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'zzz',
            ),
          ],
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.notFound);
    });

    test(
      'janela de datas é traduzida para filtros from/to na agenda',
      () async {
        final blocks = FakeAgendaBlockRepository(
          initialBlocks: [block(id: 'b1', start: DateTime(2026, 8, 29, 14))],
        );
        final quotes = FakeQuoteRepository(
          initialQuotes: [
            quoteWithEvent(id: 'q1', date: DateTime(2026, 8, 30)),
          ],
        );
        final gateway = LocalAssistantReadGateway(
          additionalAdapters: {
            AssistantReadModules.agenda: AgendaAssistantReadAdapter(
              AgendaQueryService(blocks, quotes),
            ),
          },
        );
        final service = LocalPlayModuleQueryService(gateway: gateway);

        final result = await service.query(
          request: PlayModuleQueryRequest(
            module: PlayModule.agenda,
            windowFrom: DateTime(2026, 8, 29),
            windowTo: DateTime(2026, 8, 30),
          ),
          capabilities: caps,
        );

        expect(result.kind, PlayModuleQueryResultKind.found);
        expect(result.records, hasLength(2));
        expect(
          result.records.map((r) => r.displayName),
          containsAll(['Montagem b1', 'Evento q1']),
        );
      },
    );

    test('consulta quotes por janela do evento', () async {
      final quotes = FakeQuoteRepository(
        initialQuotes: [
          quoteWithEvent(id: 'q1', date: DateTime(2026, 8, 29)),
          quoteWithEvent(id: 'q2', date: DateTime(2026, 9, 10)),
        ],
      );
      final gateway = LocalAssistantReadGateway(
        quoteAdapter: QuoteAssistantReadAdapter(QuoteQueryService(quotes)),
      );
      final service = LocalPlayModuleQueryService(gateway: gateway);

      final result = await service.query(
        request: PlayModuleQueryRequest(
          module: PlayModule.quote,
          windowFrom: DateTime(2026, 8, 29),
          windowTo: DateTime(2026, 8, 29),
        ),
        capabilities: caps,
      );

      expect(result.kind, PlayModuleQueryResultKind.found);
      expect(result.records, hasLength(1));
      expect(result.records.single.attributes['eventName'], 'Evento q1');
    });
  });

  group('C2 playModuleQueryPortProvider composição raiz', () {
    test('compõe gateway multi-módulo com repositórios reais', () async {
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
                quoteWithEvent(id: 'q1', date: DateTime(2026, 8, 29)),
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

      final port = container.read(playModuleQueryPortProvider);
      final caps = AssistantCapabilities.localPlayUi();

      final clients = await port.query(
        request: PlayModuleQueryRequest(
          module: PlayModule.client,
          filters: const [
            AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'acme',
            ),
          ],
        ),
        capabilities: caps,
      );
      expect(clients.kind, PlayModuleQueryResultKind.found);
      expect(clients.records.single.displayName, 'Acme Eventos');

      final agenda = await port.query(
        request: PlayModuleQueryRequest(
          module: PlayModule.agenda,
          windowFrom: DateTime(2026, 8, 29),
          windowTo: DateTime(2026, 8, 31),
        ),
        capabilities: caps,
      );
      expect(agenda.kind, PlayModuleQueryResultKind.found);
      expect(
        agenda.records.map((r) => r.displayName),
        containsAll(['Evento q1', 'Montagem b1']),
      );
    });
  });
}
