import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agenda_tools_query_port.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

import '../../../agenda/fakes/fake_agenda_block_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';

/// FEATURE-025 — as perguntas da Fase 4 ponta a ponta, com dados REAIS.
///
/// O clock é fixo em sábado, 26/09/2026 15:00, e a agenda contém apenas:
/// - hoje (sábado) 26/09: Casamento Silva 10:00–14:00
/// - amanhã 27/09: Festa Souza 20:00–23:00 e Show Lima 20:30–22:30 (conflito)
AgendaBlock _blk(String id, String title, DateTime start, DateTime end) {
  return AgendaBlock(
    id: id,
    title: title,
    start: start,
    end: end,
    createdAt: start,
    updatedAt: start,
  );
}

/// C2 delegate: só é usado para módulos que não são a agenda.
class _NoopModulePort implements PlayModuleQueryPort {
  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    return PlayModuleQueryResult(
      module: request.module,
      kind: PlayModuleQueryResultKind.notFound,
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
        checkedAt: DateTime.utc(2026, 9, 26),
      );
}

void main() {
  // Sábado, 26/09/2026.
  final now = DateTime(2026, 9, 26, 15);
  final caps = AssistantCapabilities.localPlayUi(demoFriendly: true).copyWith(
    canPlayModelContext: true,
    canPlayDiagnosticSurfaces: false,
  );

  late FakeAgendaBlockRepository blocks;

  PlayLocalPipeline build() {
    final noop = _NoopModulePort();
    return PlayLocalPipeline(
      capabilities: caps,
      moduleQueryPort: AgendaToolsQueryPort(
        noop,
        agendaTools: LocalAgendaTools(
          AgendaQueryService(blocks, FakeQuoteRepository()),
          // O MESMO relógio fixo do pipeline: sem isso, "próximo evento" seria
          // filtrado pelo relógio real da máquina e o resultado dependeria da
          // hora em que a suíte roda (o cenário é congelado em 26/09 15:00).
          clock: () => now,
        ),
      ),
      agendaTools: LocalAgendaTools(
        AgendaQueryService(blocks, FakeQuoteRepository()),
        clock: () => now,
      ),
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: _UnavailableModelPort(),
        moduleQueryPort: noop,
      ),
      clock: () => now,
    );
  }

  setUp(() {
    blocks = FakeAgendaBlockRepository(
      initialBlocks: [
        _blk(
          'oggi',
          'Casamento Silva',
          DateTime(2026, 9, 26, 10),
          DateTime(2026, 9, 26, 14),
        ),
        _blk(
          'festa',
          'Festa Souza',
          DateTime(2026, 9, 27, 20),
          DateTime(2026, 9, 27, 23),
        ),
        _blk(
          'show',
          'Show Lima',
          DateTime(2026, 9, 27, 20, 30),
          DateTime(2026, 9, 27, 22, 30),
        ),
      ],
    );
  });

  group('FEATURE-025 Fase 4 — perguntas reais', () {
    test('"O que tenho hoje?" lista os eventos reais do dia', () async {
      final reply = await build().process('O que tenho hoje?');

      expect(reply.replyText, contains('Casamento Silva'));
      expect(reply.replyText, contains('10h'));
    });

    test('"Tenho alguma coisa amanhã?" consulta o dia seguinte', () async {
      final reply = await build().process('Tenho alguma coisa amanhã?');

      expect(reply.replyText, contains('Festa Souza'));
      expect(reply.replyText, contains('Show Lima'));
    });

    test('"O que tenho dia 27?" usa a data explícita', () async {
      final reply = await build().process('O que tenho dia 27?');

      expect(reply.replyText, contains('Festa Souza'));
      expect(reply.replyText, contains('Show Lima'));
      expect(reply.replyText, isNot(contains('Casamento Silva')));
    });

    test('"Estou livre sábado?" responde com a disponibilidade real', () async {
      final reply = await build().process('Estou livre sábado?');

      expect(reply.replyText.toLowerCase(), contains('livre'));
    });

    test('"Estou livre dia 27 depois das 20h?" analisa a janela real', () async {
      final reply = await build().process(
        'Estou livre dia 27 depois das 20h?',
      );

      // 20h às 23h ocupado pelos dois eventos; 23h à meia-noite livre.
      expect(reply.replyText, contains('23:00'));
      expect(reply.replyText, contains('compromisso'));
    });

    test('"Qual é meu próximo evento?" devolve o próximo real', () async {
      final reply = await build().process('Qual é meu próximo evento?');

      expect(reply.replyText, contains('Festa Souza'));
      expect(reply.replyText, contains('20h'));
    });

    test('"Que horas começa o evento de amanhã?" informa o horário real', () async {
      final reply = await build().process(
        'Que horas começa o evento de amanhã?',
      );

      expect(reply.replyText, contains('20h'));
    });

    test('"Tenho conflito no sábado?" (sem conflito) responde de forma positiva', () async {
      final reply = await build().process('Tenho conflito no sábado?');

      expect(reply.replyText, contains('Não encontrei conflitos'));
    });

    test('"Tenho conflito amanhã?" encontra o par sobreposto real', () async {
      final reply = await build().process('Tenho conflito amanhã?');

      expect(reply.replyText, contains('1 conflito'));
      expect(reply.replyText, contains('Festa Souza'));
      expect(reply.replyText, contains('Show Lima'));
    });

    test('nenhuma resposta afirma algo que não foi consultado', () async {
      final reply = await build().process('O que tenho dia 27?');

      expect(reply.replyText, isNot(contains('feito')));
      expect(reply.replyText, isNot(contains('criado')));
      expect(reply.replyText, isNot(contains('alterado')));
    });
  });
}
