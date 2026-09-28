import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/context_memory/context_history.dart';
import 'package:eventpro/features/assistant/domain/context_memory/conversation_context.dart';
import 'package:eventpro/features/assistant/domain/context_memory/session_context.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

/// Fake C2 port — returns fixed allowlisted + PII records per module.
class _FakeModuleQueryPort implements PlayModuleQueryPort {
  _FakeModuleQueryPort({this.failClient = false});

  final bool failClient;
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    switch (request.module) {
      case PlayModule.client:
        if (failClient) {
          return PlayModuleQueryResult(
            module: PlayModule.client,
            kind: PlayModuleQueryResultKind.internalFallback,
            failureMessage: 'falha simulada',
          );
        }
        return PlayModuleQueryResult(
          module: PlayModule.client,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'Marcelo DJ',
              attributes: {
                'name': 'Marcelo DJ',
                'type': 'company',
                'city': 'São Paulo',
                'email': 'marcelo@example.com',
                'phone': '(11) 99999-9999',
              },
            ),
          ],
        );
      case PlayModule.agenda:
        return PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'Montagem Festa',
              attributes: {
                'title': 'Montagem Festa',
                'kind': 'montagem',
                'startIso': '2026-08-30T14:00:00',
                'localAddress': 'Rua Secreta, 100',
              },
            ),
          ],
        );
      case PlayModule.quote:
        return PlayModuleQueryResult(
          module: PlayModule.quote,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'ORC-2026-0001',
              attributes: {
                'number': 'ORC-2026-0001',
                'status': 'approved',
                'totalCents': '2500000',
                'internalMargin': '0.42',
              },
            ),
          ],
        );
      default:
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.notFound,
        );
    }
  }
}

/// Fake model provider — echoes the user content back, or fails on demand.
class _FakeModelPort implements AssistantModelProviderPort {
  _FakeModelPort({this.fail = false});

  final bool fail;
  AssistantModelRequest? lastRequest;

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    lastRequest = request;
    if (fail) {
      return AssistantModelResponse(
        id: 'err-1',
        providerId: 'fake',
        modelId: 'fake-model',
        content: '',
        createdAt: DateTime.utc(2026, 8, 24, 12),
        error: const AssistantModelError(
          code: 'provider_unavailable',
          message: 'backend indisponível',
          retryable: true,
        ),
      );
    }
    return AssistantModelResponse(
      id: 'resp-1',
      providerId: 'fake',
      modelId: 'fake-model',
      content: 'Resumo determinístico: ${request.lastUserText}',
      createdAt: DateTime.utc(2026, 8, 24, 12),
      usage: const AssistantModelUsage(
        promptTokens: 10,
        completionTokens: 5,
        totalTokens: 15,
      ),
      finishReason: 'stop',
    );
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      Stream.value(
        AssistantModelResponse(
          id: 'resp-1',
          providerId: 'fake',
          modelId: 'fake-model',
          content: 'ok',
          createdAt: DateTime.utc(2026, 8, 24, 12),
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
        checkedAt: DateTime.utc(2026, 8, 24, 12),
      );
}

final _session = SessionContext(
  sessionId: 's1',
  updatedAt: DateTime(2026, 8, 23, 12),
);

final _context = ConversationContext(
  session: _session,
  history: ContextHistory(),
);

void main() {
  final caps = AssistantCapabilities.localPlayUi();

  group('C5.3 LocalPlayModelOrchestrator', () {
    test('1. fluxo completo C1→C3→C2→selector→builder→provider com contexto '
        'allowlisted', () async {
      final modulePort = _FakeModuleQueryPort();
      final modelPort = _FakeModelPort();
      final orchestrator = LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
        clock: () => DateTime(2026, 8, 23, 12),
      );

      final turn = await orchestrator.run(
        sourceText:
            'Quais são os compromissos de amanhã? e o orçamento aprovado '
            'do cliente',
        capabilities: caps,
        context: _context,
        intentTypeName: 'checkSchedule',
      );

      // C3 executed at least the agenda module.
      expect(turn.execution, isNotNull);
      expect(turn.execution!.executed, isTrue);

      // C2 port was called.
      expect(modulePort.requests, isNotEmpty);
      expect(
        modulePort.requests.map((r) => r.module.name).toSet(),
        containsAll(<String>['agenda', 'quote']),
      );

      // Selection present with allowlisted attributes only.
      expect(turn.selection.entries, isNotEmpty);
      final agenda = turn.selection.entries.firstWhere(
        (e) => e.module == PlayModule.agenda,
      );
      expect(agenda.attributes.keys, isNot(contains('localAddress')));
      expect(turn.selection.filteredPiiAttributes, greaterThan(0));

      // Request built and sent to the model port.
      expect(modelPort.lastRequest, isNotNull);
      final userContent = modelPort.lastRequest!.messages.last.content;
      expect(userContent, contains('Montagem Festa'));
      expect(userContent, contains('ORC-2026-0001'));

      // Response is a success from the model port.
      expect(turn.response.isSuccess, isTrue);
      expect(turn.response.content, isNotEmpty);
      expect(turn.response.usage.totalTokens, greaterThan(0));
    });

    test('2. nenhuma PII chega ao request enviado ao provider', () async {
      final modulePort = _FakeModuleQueryPort();
      final modelPort = _FakeModelPort();
      final orchestrator = LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
        clock: () => DateTime(2026, 8, 23, 12),
      );

      final turn = await orchestrator.run(
        sourceText: 'cliente e orçamento',
        capabilities: caps,
        context: _context,
        intentTypeName: 'searchClient',
      );

      expect(turn.selection.entries, isNotEmpty);
      final serialized = modelPort.lastRequest!.messages
          .map((m) => m.content)
          .join('\n');
      for (final pii in [
        'marcelo@example.com',
        '(11) 99999-9999',
        'email',
        'phone',
        'localAddress',
        'Rua Secreta',
        'internalMargin',
      ]) {
        expect(serialized, isNot(contains(pii)));
      }
    });

    test(
      '3. falha do provider vira erro estruturado — nunca resposta inventada',
      () async {
        final modulePort = _FakeModuleQueryPort();
        final modelPort = _FakeModelPort(fail: true);
        final orchestrator = LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
          clock: () => DateTime(2026, 8, 23, 12),
        );

        final turn = await orchestrator.run(
          sourceText: 'agenda',
          capabilities: caps,
          context: _context,
          intentTypeName: 'checkSchedule',
        );

        expect(turn.response.isSuccess, isFalse);
        expect(turn.response.error, isNotNull);
        expect(turn.response.error!.code, 'provider_unavailable');
        expect(turn.response.error!.retryable, isTrue);
        // A falha nunca é mascarada como conteúdo de sucesso.
        expect(turn.response.content, isEmpty);
      },
    );

    test('4. falha do módulo C2 (client) não é mascarada — vira emptyResults/'
        'registro de falha, mas não derruba o turno', () async {
      final modulePort = _FakeModuleQueryPort(failClient: true);
      final modelPort = _FakeModelPort();
      final orchestrator = LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
        clock: () => DateTime(2026, 8, 23, 12),
      );

      final turn = await orchestrator.run(
        sourceText: 'cliente',
        capabilities: caps,
        context: _context,
        intentTypeName: 'searchClient',
      );

      // O request ainda é enviado (sem dados inventados do cliente).
      expect(modelPort.lastRequest, isNotNull);
      expect(turn.response.isSuccess, isTrue);
      final serialized = modelPort.lastRequest!.messages
          .map((m) => m.content)
          .join('\n');
      expect(serialized, isNot(contains('Marcelo DJ')));
    });

    test(
      '5. plano sem consulta gera seleção vazia + request honesto',
      () async {
        final modulePort = _FakeModuleQueryPort();
        final modelPort = _FakeModelPort();
        final orchestrator = LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
          clock: () => DateTime(2026, 8, 23, 12),
        );

        final turn = await orchestrator.run(
          sourceText: 'apenas uma saudação',
          capabilities: caps,
          context: _context,
          intentTypeName: 'unknown',
        );

        expect(turn.execution, isNotNull);
        expect(turn.execution!.executed, isFalse);
        expect(turn.selection.isEmpty, isTrue);
        expect(modelPort.lastRequest, isNotNull);
        final user = modelPort.lastRequest!.messages.last.content;
        expect(user, contains('nenhuma consulta foi executada'));
        expect(turn.response.isSuccess, isTrue);
      },
    );
  });
}
