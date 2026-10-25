import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_role.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

// FEATURE-023/024 — conversação do DJ PRO AI: continuidade real, follow-ups
// anafóricos determinísticos e nenhuma reapresentação depois de um "obrigado".
//
// Estes testes cobrem os 4 fluxos obrigatórios da diretriz. O modelo é um fake
// que registra o request exato (sem rede); o módulo é um fake que devolve
// registros reais por janela, provando que a consulta acontece de verdade.

const _today = '2026-07-23';
const _tomorrow = '2026-07-24';

/// Fake do C2 que responde por janela consultada — assim é possível provar que
/// "e amanhã?" consultou mesmo o dia seguinte.
class _WindowAwareModulePort implements PlayModuleQueryPort {
  _WindowAwareModulePort({this.tomorrowVenue});

  /// Quando nulo, o evento de amanhã não tem local confirmado.
  final String? tomorrowVenue;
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

    final from = request.windowFrom;
    if (from != null && _iso(from) == _tomorrow) {
      return PlayModuleQueryResult(
        module: PlayModule.agenda,
        kind: PlayModuleQueryResultKind.found,
        totalMatched: 1,
        records: [
          PlayModuleQueryRecord(
            displayName: 'Aniversário Cleyton e Meúri',
            attributes: {
              'title': 'Aniversário Cleyton e Meúri',
              'kind': 'event',
              'startIso': '${_tomorrow}T18:00:00',
              'endIso': '${_tomorrow}T23:30:00',
              'venue': ?tomorrowVenue,
            },
          ),
        ],
      );
    }

    return PlayModuleQueryResult(
      module: PlayModule.agenda,
      kind: PlayModuleQueryResultKind.found,
      totalMatched: 2,
      records: const [
        PlayModuleQueryRecord(
          displayName: 'Passagem de som Rancho',
          attributes: {
            'title': 'Passagem de som Rancho',
            'kind': 'soundcheck',
            'startIso': '${_today}T17:05:00',
            'endIso': '${_today}T18:00:00',
          },
        ),
        PlayModuleQueryRecord(
          displayName: 'Aniversário Cleyton e Meúri',
          attributes: {
            'title': 'Aniversário Cleyton e Meúri',
            'kind': 'event',
            'startIso': '${_today}T18:00:00',
          },
        ),
      ],
    );
  }
}

enum _ModelMode { answers, unavailable }

class _RecordingModelPort implements AssistantModelProviderPort {
  _RecordingModelPort({this.mode = _ModelMode.answers});

  final _ModelMode mode;
  final List<AssistantModelRequest> requests = [];

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    requests.add(request);
    if (mode == _ModelMode.unavailable) {
      throw http.ClientException('modelo indisponível (simulado)');
    }
    return AssistantModelResponse(
      id: 'resp-${requests.length}',
      providerId: 'fake',
      modelId: 'fake-model',
      content: 'RESPOSTA_MODELO ${requests.length}: ${request.lastUserText}',
      createdAt: _at,
      finishReason: 'stop',
    );
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      Stream.value(
        AssistantModelResponse(
          id: 'resp-stream',
          providerId: 'fake',
          modelId: 'fake-model',
          content: 'ok',
          createdAt: _at,
        ),
      );

  @override
  Future<int> countTokens(AssistantModelRequest request) async =>
      request.messages.fold<int>(0, (sum, m) => sum + m.content.length);

  @override
  bool supportsVision() => false;

  @override
  bool supportsAudio() => false;

  @override
  bool supportsTools() => false;

  @override
  bool supportsJson() => true;

  @override
  Future<AssistantModelProviderHealth> health() async =>
      AssistantModelProviderHealth(
        status: AssistantModelProviderHealthStatus.healthy,
        checkedAt: _at,
      );
}

final DateTime _at = DateTime.utc(2026, 7, 23, 12);

String _iso(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

void main() {
  // Sexta-feira, 12h UTC. Horário local usado só para a saudação.
  final now = DateTime.utc(2026, 7, 23, 12);
  DateTime clock() => now;
  final caps = AssistantCapabilities.localPlayUi(demoFriendly: true)
      .copyWith(canPlayModelContext: true, canPlayDiagnosticSurfaces: false);

  PlayLocalPipeline build({
    required _WindowAwareModulePort modulePort,
    required _RecordingModelPort modelPort,
    AssistantCapabilities? capabilities,
  }) {
    return PlayLocalPipeline(
      capabilities: capabilities ?? caps,
      moduleQueryPort: modulePort,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
      ),
      clock: clock,
    );
  }

  group('FEATURE-023 — o histórico da conversa chega ao modelo', () {
    test('2º turno envia system + turno anterior + pergunta atual', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort();
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      final first = await pipeline.process('Como está minha agenda hoje?');
      expect(first.replyText, contains('RESPOSTA_MODELO 1'));

      await pipeline.process('Obrigado, e o restante?');

      expect(modelPort.requests, hasLength(2));
      final second = modelPort.requests[1];
      // system + (user, assistant) do turno anterior + user atual.
      expect(second.messages, hasLength(4));
      expect(second.messages[0].role, AssistantModelRole.system);
      expect(second.messages[1].role, AssistantModelRole.user);
      expect(second.messages[2].role, AssistantModelRole.assistant);
      expect(second.messages[2].content, contains('RESPOSTA_MODELO 1'));
      expect(second.messages[3].role, AssistantModelRole.user);
    });

    test('os dados reais do turno anterior continuam no contexto seguinte', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort();
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      await pipeline.process('Como está minha agenda hoje?');
      await pipeline.process('E amanhã?');

      // O bloco do 1º turno (com os registros reais) virou entrada de histórico.
      final history = modelPort.requests[1];
      expect(history.messages[1].content, contains('Passagem de som Rancho'));
      expect(history.messages[1].content, contains('Aniversário Cleyton e Meúri'));
    });

    test('clearContextMemory zera o histórico', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort();
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      await pipeline.process('Como está minha agenda hoje?');
      pipeline.clearContextMemory();
      await pipeline.process('Olá');

      expect(modelPort.requests[1].messages, hasLength(2));
    });
  });

  group('Fluxo 1 — agenda hoje, ordinal, término e agradecimento', () {
    test('sequência completa sem reapresentação', () async {
      final modulePort = _WindowAwareModulePort();
      // Modelo indisponível: prova o caminho determinístico (fallback).
      final modelPort = _RecordingModelPort(mode: _ModelMode.unavailable);
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      final agenda = await pipeline.process('Como está minha agenda hoje?');
      expect(agenda.replyText, contains('2 compromissos'));

      final primeiro = await pipeline.process('Qual é o primeiro?');
      expect(primeiro.replyText, contains('Passagem de som Rancho'));
      expect(primeiro.replyText, contains('17:05'));

      final termina = await pipeline.process('Que horas termina?');
      expect(termina.replyText, contains('Passagem de som Rancho'));
      expect(termina.replyText, contains('18:00'));

      final obrigado = await pipeline.process('ok obrigado');
      expect(obrigado.replyText, isNot(contains('Sou o DJ PRO AI')));
      expect(obrigado.replyText, isNot(contains('assistente do OPPER PRO')));
      expect(obrigado.replyText.toLowerCase(), contains('por nada'));
    });

    test('ordinal sem horário de término informa honestamente', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort(mode: _ModelMode.unavailable);
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      await pipeline.process('Como está minha agenda hoje?');
      // O 2º evento não tem endIso no fake.
      final segundo = await pipeline.process('E o segundo?');
      expect(segundo.replyText, contains('Aniversário Cleyton e Meúri'));

      final termina = await pipeline.process('Que horas termina?');
      expect(termina.replyText, contains('não tenho o horário de término'));
    });
  });

  group('Fluxo 2 — "e amanhã?" mantém o contexto de Agenda', () {
    test('consulta a janela de amanhã e responde com o evento real', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort(mode: _ModelMode.unavailable);
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      await pipeline.process('Como está minha agenda hoje?');
      final amanha = await pipeline.process('E amanhã?');

      expect(amanha.replyText, contains('Aniversário Cleyton e Meúri'));
      final lastAgendaRequest = modulePort.requests.last;
      expect(lastAgendaRequest.windowFrom, isNotNull);
      expect(_iso(lastAgendaRequest.windowFrom!), _tomorrow);
    });
  });

  group('Fluxo 3 — "onde é o aniversário?"', () {
    test('sem local cadastrado informa que ainda não está cadastrado', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort(mode: _ModelMode.unavailable);
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      await pipeline.process('Como está minha agenda amanhã?');
      final onde = await pipeline.process('Onde é o aniversário?');

      expect(onde.replyText, contains('Aniversário Cleyton e Meúri'));
      expect(onde.replyText, contains('ainda não está cadastrado'));
    });

    test('com local cadastrado responde o local real', () async {
      final modulePort = _WindowAwareModulePort(
        tomorrowVenue: 'Rancho Vale Verde',
      );
      final modelPort = _RecordingModelPort(mode: _ModelMode.unavailable);
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      await pipeline.process('Como está minha agenda amanhã?');
      final onde = await pipeline.process('Onde é o aniversário?');

      expect(onde.replyText, contains('Rancho Vale Verde'));
      expect(onde.replyText, isNot(contains('ainda não está cadastrado')));
    });
  });

  group('Fluxo 4 — conversa nova e saudação por horário', () {
    test('primeira resposta se apresenta; a segunda não repete', () async {
      final modulePort = _WindowAwareModulePort();
      final modelPort = _RecordingModelPort(mode: _ModelMode.unavailable);
      final pipeline = build(modulePort: modulePort, modelPort: modelPort);

      final primeira = await pipeline.process('Olá');
      expect(primeira.replyText, contains('Sou o DJ PRO AI'));

      final segunda = await pipeline.process('Tudo bem?');
      expect(segunda.replyText, isNot(contains('Sou o DJ PRO AI')));
    });

    test('saudação segue o relógio local', () {
      expect(
        PlayConversationController.greetingFor(DateTime(2026, 7, 23, 8)),
        'Bom dia!',
      );
      expect(
        PlayConversationController.greetingFor(DateTime(2026, 7, 23, 14)),
        'Boa tarde!',
      );
      expect(
        PlayConversationController.greetingFor(DateTime(2026, 7, 23, 21)),
        'Boa noite!',
      );
    });
  });
}
