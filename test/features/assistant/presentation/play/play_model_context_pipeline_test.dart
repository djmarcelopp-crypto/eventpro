import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:eventpro/app/providers/play_model_context_provider.dart';
import 'package:eventpro/app/providers/play_module_query_provider.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_page.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/deepseek_assistant_model_provider.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

// C5.4 — deterministic PLAY pipeline tests with the real LLM reply enabled
// (canPlayModelContext) and C4 local synthesis as the safe fallback. The
// model port is a fake recording the exact request — no real network, no PII.

class _FakeModuleQueryPort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    switch (request.module) {
      case PlayModule.agenda:
        return PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'Montagem Alfa',
              attributes: {
                'title': 'Montagem Alfa',
                'startIso': '2026-07-24T14:00:00',
                // PII-like — must never be selected nor transmitted.
                'localAddress': 'Av. Secreta, 100',
                'notes': 'nota interna sintética',
              },
            ),
            PlayModuleQueryRecord(
              displayName: 'Festa Beta',
              attributes: {
                'title': 'Festa Beta',
                'startIso': '2026-07-24T20:00:00',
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

enum _ModelFailMode { none, structuredError, throws, emptyContent }

class _FakeModelPort implements AssistantModelProviderPort {
  _FakeModelPort({
    this.failMode = _ModelFailMode.none,
    this.errorCode = 'provider_unavailable',
  });

  final _ModelFailMode failMode;
  final String errorCode;
  final List<AssistantModelRequest> requests = [];

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    requests.add(request);
    switch (failMode) {
      case _ModelFailMode.structuredError:
        return AssistantModelResponse(
          id: 'err-1',
          providerId: 'fake',
          modelId: 'fake-model',
          content: '',
          createdAt: _at,
          error: AssistantModelError(
            code: errorCode,
            message: 'erro simulado',
            retryable: true,
          ),
        );
      case _ModelFailMode.throws:
        throw http.ClientException('falha de conexão simulada');
      case _ModelFailMode.emptyContent:
        return AssistantModelResponse(
          id: 'resp-empty',
          providerId: 'fake',
          modelId: 'fake-model',
          content: '   ',
          createdAt: _at,
          finishReason: 'stop',
        );
      case _ModelFailMode.none:
        return AssistantModelResponse(
          id: 'resp-1',
          providerId: 'fake',
          modelId: 'fake-model',
          content: 'Resposta real do modelo para: ${request.lastUserText}',
          createdAt: _at,
          usage: AssistantModelUsage(
            promptTokens: 5,
            completionTokens: 3,
            totalTokens: 8,
          ),
          finishReason: 'stop',
        );
    }
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) =>
      Stream.value(
        AssistantModelResponse(
          id: 'resp-1',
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

void main() {
  final now = DateTime.utc(2026, 7, 23, 12); // Thursday.
  DateTime clock() => now;
  final caps = AssistantCapabilities.localPlayUi(
    demoFriendly: true,
  ).copyWith(canPlayModelContext: true);
  final defaultCaps = AssistantCapabilities.localPlayUi();

  PlayLocalPipeline buildPipeline({
    required _FakeModelPort modelPort,
    required _FakeModuleQueryPort modulePort,
    AssistantCapabilities? capabilities,
    bool injectOrchestrator = true,
  }) {
    return PlayLocalPipeline(
      capabilities: capabilities ?? caps,
      moduleQueryPort: modulePort,
      modelOrchestrator: injectOrchestrator
          ? LocalPlayModelOrchestrator(
              port: modelPort,
              moduleQueryPort: modulePort,
            )
          : null,
      clock: clock,
    );
  }

  void expectNoTechnicalDiagnostics(String text) {
    for (final term in [
      'DeepSeek',
      'provider',
      'HTTP',
      'http',
      'timeout',
      'latency',
      'token',
      'Bearer',
      'Authorization',
      'status:',
      'Exception',
      'ClientException',
      'unavailable',
      'invalid_response',
      'missing_',
      'erro interno',
    ]) {
      expect(
        text,
        isNot(contains(term)),
        reason: 'diagnóstico técnico não pode aparecer: "$term"',
      );
    }
  }

  group('C5.4 — DeepSeek real no pipeline PLAY (determinístico)', () {
    test(
      '1. pergunta simples "Olá" usa a resposta real do modelo no chatbox',
      () async {
        final modelPort = _FakeModelPort();
        final modulePort = _FakeModuleQueryPort();
        final result = await buildPipeline(
          modelPort: modelPort,
          modulePort: modulePort,
        ).process('Olá');

        expect(result.modelReplyUsed, isTrue);
        expect(result.modelSelection, isNotNull);
        expect(result.replyText, startsWith('Resposta real do modelo para:'));
        // C4 não assumiu a resposta — segue no modo vazio.
        expect(result.synthesis, isNotNull);
        expect(result.synthesis!.empty, isTrue);
        expect(result.altersErp, isFalse);
        expect(result.executes, isFalse);
      },
    );

    test('2. pergunta OPPER PRO com contexto → seleção allowlisted + resposta '
        'real', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelReplyUsed, isTrue);
      final selection = result.modelSelection;
      expect(selection, isNotNull);
      expect(selection!.entries, isNotEmpty);
      expect(
        selection.entries.map((e) => e.displayName),
        containsAll(['Montagem Alfa', 'Festa Beta']),
      );
      expect(selection.filteredPiiAttributes, greaterThan(0));
      expect(result.replyText, startsWith('Resposta real do modelo para:'));
    });

    test('3. C1 resolve a data natural e alimenta o contexto', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      final date = result.dateResolution;
      expect(date, isNotNull);
      expect(date!.resolved, isTrue);
      expect(date.label, contains('24/07/2026'));
    });

    test('4. C3/C2 executados uma vez — sem duplicação — e request contém o '
        'contexto serializado', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      final execution = result.queryPlannerExecution;
      expect(execution, isNotNull);
      expect(execution!.executed, isTrue);
      // O port C2 foi consultado exatamente uma vez para a agenda.
      expect(
        modulePort.requests.where((r) => r.module == PlayModule.agenda).length,
        1,
        reason: 'C1/C2/C3 não podem ser executados de novo pelo C5.4',
      );

      final request = modelPort.requests.single;
      final serialized = request.messages.map((m) => m.content).join('\n');
      expect(serialized, contains('Montagem Alfa'));
      expect(serialized, contains('Festa Beta'));
      expect(serialized, contains('Quais compromissos tenho amanhã?'));
    });

    test('5. seguimento "E o primeiro?" preserva Context Memory e contexto '
        'da sessão', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final pipeline = buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      );

      final first = await pipeline.process('Quais compromissos tenho amanhã?');
      expect(first.modelReplyUsed, isTrue);
      final sessionId = pipeline.contextMemory.conversation.session.sessionId;

      final second = await pipeline.process('E o primeiro?');
      expect(second.modelReplyUsed, isTrue);
      // Context Memory preservado entre turnos (mesma sessão).
      expect(pipeline.contextMemory.conversation.session.sessionId, sessionId);
      // O provider real foi chamado nos dois turnos.
      expect(modelPort.requests, hasLength(2));
      final followUpRequest = modelPort.requests.last;
      expect(followUpRequest.lastUserText, contains('E o primeiro?'));
    });

    test(
      '6. provider indisponível (erro estruturado) → fallback C4 natural',
      () async {
        final modelPort = _FakeModelPort(
          failMode: _ModelFailMode.structuredError,
        );
        final modulePort = _FakeModuleQueryPort();
        final result = await buildPipeline(
          modelPort: modelPort,
          modulePort: modulePort,
        ).process('Quais compromissos tenho amanhã?');

        expect(result.modelReplyUsed, isFalse);
        expect(result.modelSelection, isNotNull);
        expect(result.synthesis, isNotNull);
        expect(result.synthesis!.empty, isFalse);
        expect(result.synthesis!.kind, 'answered');
        expect(result.replyText, contains('Você tem 2 compromissos'));
        expect(result.replyText, contains('Montagem Alfa'));
        expectNoTechnicalDiagnostics(result.replyText);
      },
    );

    test('7. HTTP error → fallback C4 natural', () async {
      final modelPort = _FakeModelPort(
        failMode: _ModelFailMode.structuredError,
        errorCode: 'provider_error',
      );
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelReplyUsed, isFalse);
      expect(result.replyText, contains('Você tem 2 compromissos'));
      expectNoTechnicalDiagnostics(result.replyText);
    });

    test('8. resposta vazia/inválida → fallback seguro via C4', () async {
      final modelPort = _FakeModelPort(failMode: _ModelFailMode.emptyContent);
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelReplyUsed, isFalse);
      expect(result.replyText, contains('Você tem 2 compromissos'));
      expectNoTechnicalDiagnostics(result.replyText);
    });

    test('9. throw do provider → fallback C4 sem quebrar o turno', () async {
      final modelPort = _FakeModelPort(failMode: _ModelFailMode.throws);
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelReplyUsed, isFalse);
      expect(result.replyText, contains('Você tem 2 compromissos'));
      expectNoTechnicalDiagnostics(result.replyText);
    });

    test(
      '10. nenhum diagnóstico técnico na resposta (sucesso e fallback)',
      () async {
        final successPort = _FakeModelPort();
        final modulePort = _FakeModuleQueryPort();
        final success = await buildPipeline(
          modelPort: successPort,
          modulePort: modulePort,
        ).process('Olá');
        expectNoTechnicalDiagnostics(success.replyText);

        final failPort = _FakeModelPort(
          failMode: _ModelFailMode.structuredError,
        );
        final fallback = await buildPipeline(
          modelPort: failPort,
          modulePort: _FakeModuleQueryPort(),
        ).process('Quais compromissos tenho amanhã?');
        expectNoTechnicalDiagnostics(fallback.replyText);
      },
    );

    test('11. nenhuma PII transmitida na requisição ao modelo', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelSelection!.filteredPiiAttributes, greaterThan(0));
      final serialized = modelPort.requests.single.messages
          .map((m) => m.content)
          .join('\n');
      for (final pii in [
        'Av. Secreta',
        'nota interna sintética',
        'localAddress',
        'notes',
      ]) {
        expect(serialized, isNot(contains(pii)));
      }
    });

    test('12. API key nunca presente no payload Flutter', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
      ).process('Olá');

      final payload = modelPort.requests.single.toDeterministicMap().toString();
      for (final term in [
        'Authorization',
        'Bearer',
        'apiKey',
        'api_key',
        'secret',
        'DJPROAI_SECRET',
      ]) {
        expect(payload, isNot(contains(term)));
      }
    });

    test('13. capability default false → modelo nunca é chamado (MASTER '
        'preservada no pipeline)', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
        capabilities: defaultCaps,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelReplyUsed, isFalse);
      expect(modelPort.requests, isEmpty);
      // C4 segue respondendo como antes (VM de debug fica vazia porque
      // `canPlaySynthesisDebug` está off — a prova real é o replyText).
      expect(result.synthesis, isNotNull);
      expect(result.replyText, contains('Você tem 2 compromissos'));
    });

    test('14. capability ativa sem orquestrador injetado → C4 responde '
        '(sem quebra)', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _FakeModuleQueryPort();
      final result = await buildPipeline(
        modelPort: modelPort,
        modulePort: modulePort,
        injectOrchestrator: false,
      ).process('Quais compromissos tenho amanhã?');

      expect(result.modelReplyUsed, isFalse);
      expect(modelPort.requests, isEmpty);
      expect(result.replyText, contains('Você tem 2 compromissos'));
    });

    test('15. provider real não duplicado na composição', () {
      final container = ProviderContainer(
        overrides: [
          playModuleQueryPortProvider.overrideWithValue(_FakeModuleQueryPort()),
        ],
      );
      addTearDown(container.dispose);

      final orchestrator = container.read(playModelOrchestratorProvider);
      final again = container.read(playModelOrchestratorProvider);
      // Riverpod cache — uma única instância do orquestrador (e do port).
      expect(identical(orchestrator, again), isTrue);
      final local = orchestrator as LocalPlayModelOrchestrator;
      expect(local.port, isA<DeepSeekAssistantModelProvider>());
    });
  });

  group('C5.4 — MASTER visual preservada (widget)', () {
    testWidgets('PlayPage com caps default renderiza sem modelo', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PlayPage(capabilities: AssistantCapabilities.localPlayUi()),
        ),
      );
      // O título de boas-vindas e o header AppBar exibem "DJ PRO AI".
      expect(find.text('DJ PRO AI'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PlayPage com orquestrador injetado mas capability default '
        'segue renderizando', (tester) async {
      final modelPort = _FakeModelPort();
      await tester.pumpWidget(
        MaterialApp(
          home: PlayPage(
            capabilities: AssistantCapabilities.localPlayUi(),
            modelOrchestrator: LocalPlayModelOrchestrator(
              port: modelPort,
              moduleQueryPort: _FakeModuleQueryPort(),
            ),
          ),
        ),
      );
      expect(find.text('DJ PRO AI'), findsWidgets);
      expect(tester.takeException(), isNull);
      // Nenhuma chamada ao modelo: capability continua off por padrão.
      expect(modelPort.requests, isEmpty);
    });
  });
}
