import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';

const _today = '2026-07-23';

/// C2 fake: a agenda do dia tem um compromisso com horário e local reais.
class _AgendaModulePort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    if (request.module != PlayModule.agenda) {
      return PlayModuleQueryResult(
        module: request.module,
        kind: PlayModuleQueryResultKind.notFound,
      );
    }
    return PlayModuleQueryResult(
      module: PlayModule.agenda,
      kind: PlayModuleQueryResultKind.found,
      totalMatched: 1,
      records: const [
        PlayModuleQueryRecord(
          displayName: 'Passagem de som Rancho',
          attributes: {
            'title': 'Passagem de som Rancho',
            'startIso': '${_today}T17:05:00',
            'endIso': '${_today}T18:00:00',
            'venue': 'Rancho do Vale',
          },
        ),
      ],
    );
  }
}

class _UnavailableModelPort implements AssistantModelProviderPort {
  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    throw http.ClientException('modelo indisponível (simulado)');
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      const Stream<AssistantModelResponse>.empty();

  @override
  Future<int> countTokens(AssistantModelRequest request) async => 0;

  @override
  bool supportsVision() => false;

  @override
  bool supportsAudio() => false;

  @override
  bool supportsTools() => false;

  @override
  bool supportsJson() => false;

  @override
  Future<AssistantModelProviderHealth> health() async =>
      AssistantModelProviderHealth(
        status: AssistantModelProviderHealthStatus.unavailable,
        checkedAt: DateTime.utc(2026, 7, 23),
      );
}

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
  final now = DateTime.utc(2026, 7, 23, 12);
  final caps = AssistantCapabilities.localPlayUi(demoFriendly: true).copyWith(
    canPlayModelContext: true,
    canPlayDiagnosticSurfaces: false,
  );

  PlayLocalPipeline build({
    required _AgendaModulePort modulePort,
    PlayAgendaToolPort? agendaTools,
  }) {
    return PlayLocalPipeline(
      capabilities: caps,
      moduleQueryPort: modulePort,
      agendaTools: agendaTools,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: _UnavailableModelPort(),
        moduleQueryPort: modulePort,
      ),
      clock: () => now,
    );
  }

  group('FEATURE-025 — follow-ups anafóricos da agenda', () {
    test('"E esse evento?" detalha o compromisso em pauta', () async {
      final pipeline = build(modulePort: _AgendaModulePort());

      await pipeline.process('Como está minha agenda hoje?');
      final reply = await pipeline.process('E esse evento?');

      expect(reply.replyText, contains('Passagem de som Rancho'));
      expect(reply.replyText, contains('17:05'));
      expect(reply.replyText, contains('18:00'));
      expect(reply.replyText, contains('Rancho do Vale'));
    });

    test('"E depois desse evento?" consulta a agenda REAL depois do ancorado', () async {
      final blocks = FakeAgendaBlockRepository(
        initialBlocks: [
          _block(
            'festa',
            'Festa Julina',
            DateTime(2026, 7, 23, 20),
            DateTime(2026, 7, 23, 23),
          ),
        ],
      );
      final pipeline = build(
        modulePort: _AgendaModulePort(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(blocks, FakeQuoteRepository()),
        ),
      );

      await pipeline.process('Como está minha agenda hoje?');
      final reply = await pipeline.process('E depois desse evento?');

      expect(reply.replyText, contains('Depois de Passagem de som Rancho'));
      expect(reply.replyText, contains('Festa Julina'));
      expect(reply.replyText, contains('20:00'));
    });

    test('sem nada depois, diz que não há mais nada (não inventa)', () async {
      final pipeline = build(
        modulePort: _AgendaModulePort(),
        agendaTools: LocalAgendaTools(
          AgendaQueryService(
            FakeAgendaBlockRepository(),
            FakeQuoteRepository(),
          ),
        ),
      );

      await pipeline.process('Como está minha agenda hoje?');
      final reply = await pipeline.process('E depois desse evento?');

      expect(reply.replyText, contains('não encontrei mais nada'));
      expect(reply.replyText, isNot(contains('Festa')));
    });

    test('sem tools disponíveis, admite que não conseguiu consultar', () async {
      final pipeline = build(modulePort: _AgendaModulePort());

      await pipeline.process('Como está minha agenda hoje?');
      final reply = await pipeline.process('E depois desse evento?');

      expect(reply.replyText, contains('preciso consultar a agenda'));
      expect(reply.replyText, isNot(contains('feito')));
    });

    test('"que horas termina?" continua funcionando no mesmo fio', () async {
      final pipeline = build(modulePort: _AgendaModulePort());

      await pipeline.process('Como está minha agenda hoje?');
      final reply = await pipeline.process('Que horas termina?');

      expect(reply.replyText, contains('Passagem de som Rancho'));
      expect(reply.replyText, contains('18:00'));
    });
  });
}
