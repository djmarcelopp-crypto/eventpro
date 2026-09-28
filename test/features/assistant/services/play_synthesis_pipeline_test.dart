import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/assistant/agenda_assistant_read_adapter.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/clients/assistant/client_assistant_read_adapter.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';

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

  group('AI Orchestrator C4 — síntese natural no pipeline completo', () {
    test('integração C1→C2→C3→C4: data natural resolvida vira resposta '
        'de síntese com evidência real', () async {
      final caps = AssistantCapabilities.localPlayUi(demoFriendly: true);
      final result = await PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort(
          blocks: [
            block(id: 'b1', start: DateTime(2026, 7, 25, 14)),
            block(id: 'b2', start: DateTime(2026, 7, 25, 20)),
          ],
        ),
        clock: clock,
      ).process('Quais são meus compromissos de sábado?');

      // C1 — data resolvida da linguagem natural.
      final date = result.dateResolution;
      expect(date, isNotNull);
      expect(date!.resolved, isTrue);
      expect(date.label, contains('25/07/2026'));

      // C3 → C2 — plano executado com resultados estruturados.
      final execution = result.queryPlannerExecution;
      expect(execution, isNotNull);
      expect(execution!.executed, isTrue);
      expect(execution.sequence, contains(PlayModule.agenda.name));
      final agenda = execution.results[PlayModule.agenda.name];
      expect(agenda!.kind, PlayModuleQueryResultKind.found);
      expect(agenda.records, hasLength(2));

      // C4 — resposta natural com evidência, sem jargão interno.
      final synthesis = result.synthesis;
      expect(synthesis, isNotNull);
      expect(synthesis!.kind, 'answered');
      expect(synthesis.empty, isFalse);
      expect(result.replyText, contains('Você tem 2 compromissos'));
      expect(result.replyText, contains('25/07/2026'));
      expect(result.replyText, contains('Montagem b1'));
      expect(result.replyText, contains('Montagem b2'));
      // C2 expõe apenas o dia civil — nunca inventar horário "00h".
      expect(result.replyText, isNot(contains('às 0h')));
      expect(result.replyText, isNot(contains('resultKind')));
      expect(result.replyText, isNot(contains('Intenção detectada')));
      expect(result.replyText, isNot(contains('Query executada')));
      expect(result.replyText, isNot(contains('capability')));
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
    });

    test(
      'referência "o primeiro" usa o turno anterior — sem perguntar de novo',
      () async {
        final caps = AssistantCapabilities.localPlayUi(demoFriendly: true);
        final pipeline = PlayLocalPipeline(
          capabilities: caps,
          moduleQueryPort: modulePort(
            blocks: [
              block(id: 'b1', start: DateTime(2026, 7, 25, 14)),
              block(id: 'b2', start: DateTime(2026, 7, 25, 20)),
            ],
          ),
          clock: clock,
        );

        final first = await pipeline.process(
          'Quais são meus compromissos de sábado?',
        );
        expect(first.synthesis, isNotNull);
        expect(first.replyText, contains('Montagem b1'));
        expect(first.replyText, contains('Montagem b2'));

        final second = await pipeline.process('E o primeiro?');
        expect(second.synthesis, isNotNull);
        expect(second.synthesis!.kind, 'answered');
        expect(second.synthesis!.empty, isFalse);
        expect(second.replyText, contains('O primeiro é Montagem b1'));
        expect(second.replyText, isNot(contains('Qual evento')));
        expect(second.replyText, isNot(contains('Qual item')));
      },
    );

    test('contexto entre turnos + "esse evento": usa o evento já em contexto '
        'em vez de perguntar "Qual evento?"', () async {
      final caps = AssistantCapabilities.localPlayUi(demoFriendly: true);
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort(),
        clock: clock,
      );

      // Turno 1 estabelece o evento em contexto e pede esclarecimento.
      final first = await pipeline.process(
        'Como está o evento Casamento Silva?',
      );
      expect(first.synthesis, isNotNull);
      expect(first.synthesis!.kind, 'clarification');
      expect(first.replyText, contains('Casamento'));
      expect(first.replyText, isNot(contains('Qual evento')));

      // Turno 2 — mesmo evento, sem repetir o nome; C4 usa o contexto.
      final second = await pipeline.process('Como está meu evento?');
      expect(second.synthesis, isNotNull);
      expect(second.synthesis!.kind, 'clarification');
      expect(second.replyText, contains('Casamento'));
      expect(
        second.replyText,
        isNot(contains('Qual evento você quer verificar?')),
      );
    });

    test(
      'capacidade de síntese desligada: pipeline segue sem C4 (sem regressão)',
      () async {
        final caps = AssistantCapabilities.localPlayUi().copyWith(
          canPlaySynthesis: false,
        );
        final result = await PlayLocalPipeline(
          capabilities: caps,
          moduleQueryPort: modulePort(
            blocks: [block(id: 'b1', start: DateTime(2026, 7, 25, 14))],
          ),
          clock: clock,
        ).process('Quais são meus compromissos de sábado?');

        expect(result.queryPlannerExecution, isNotNull);
        expect(result.synthesis, isNull);
        expect(result.replyText, isNotEmpty);
      },
    );
  });
}
