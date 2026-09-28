import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_coordinator.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/clients/assistant/client_assistant_read_adapter.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../clients/fakes/fake_client_repository.dart';
import '../../quotes/fakes/fake_quote_repository.dart';

void main() {
  group('C2 LocalAssistantReadGateway multi-adapter', () {
    final quoteAdapter = QuoteAssistantReadAdapter(
      QuoteQueryService(FakeQuoteRepository()),
    );
    final clientAdapter = ClientAssistantReadAdapter(
      ClientQueryService(FakeClientRepository()),
    );

    test('adapterFor despacha por módulo', () {
      final gateway = LocalAssistantReadGateway(
        quoteAdapter: quoteAdapter,
        additionalAdapters: {AssistantReadModules.client: clientAdapter},
      );

      expect(gateway.isAvailable, isTrue);
      expect(
        gateway.adapterFor(AssistantReadModules.quote),
        same(quoteAdapter),
      );
      expect(
        gateway.adapterFor(AssistantReadModules.client),
        same(clientAdapter),
      );
      expect(gateway.adapterFor(AssistantReadModules.agenda), isNull);
    });

    test('execute para módulo sem adapter retorna invalid', () async {
      final gateway = LocalAssistantReadGateway(quoteAdapter: quoteAdapter);

      final result = await gateway.execute(
        AssistantReadQuery(
          id: 'rq-miss',
          requestId: 'req-miss',
          module: AssistantReadModules.agenda,
          pagination: const AssistantReadPagination(),
        ),
      );

      expect(result.valid, isFalse);
      expect(result.failureMessage, contains('Nenhum adapter'));
    });

    test('compatibilidade com construtor legado apenas quote', () {
      final legacy = LocalAssistantReadGateway(quoteAdapter: quoteAdapter);
      expect(legacy.adapterFor(AssistantReadModules.quote), same(quoteAdapter));
    });
  });

  group('C2 LocalAssistantReadCoordinator capability por módulo', () {
    final coordinator = LocalAssistantReadCoordinator();
    final gateway = LocalAssistantReadGateway(
      additionalAdapters: {
        AssistantReadModules.client: ClientAssistantReadAdapter(
          ClientQueryService(FakeClientRepository()),
        ),
      },
    );

    test('client sem capability retorna inválido', () async {
      final result = await coordinator.execute(
        query: AssistantReadQuery(
          id: 'rq-c',
          requestId: 'req-c',
          module: AssistantReadModules.client,
          pagination: const AssistantReadPagination(),
        ),
        capabilities: const AssistantCapabilities(),
        gateway: gateway,
      );

      expect(result.valid, isFalse);
      expect(result.failureMessage, contains('Capability'));
    });

    test('agenda com capability retorna válido', () async {
      final result = await coordinator.execute(
        query: AssistantReadQuery(
          id: 'rq-a',
          requestId: 'req-a',
          module: AssistantReadModules.agenda,
          pagination: const AssistantReadPagination(),
        ),
        capabilities: const AssistantCapabilities(
          canExecuteStructuredAgendaRead: true,
        ),
        gateway: gateway,
      );

      expect(result.valid, isFalse);
      expect(result.failureMessage, contains('Nenhum adapter'));
    });
  });
}
