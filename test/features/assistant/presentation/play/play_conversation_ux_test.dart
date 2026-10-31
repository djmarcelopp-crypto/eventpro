import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

// C5.5 — single-screen premium conversation UX. Deterministic tests for:
//   · one screen (no diagnostic panels/abas) when canPlayDiagnosticSurfaces
//     is off (default);
//   · diagnostic cards hidden in the normal conversation;
//   · Enter sends exactly once / Shift+Enter inserts a newline;
//   · approved avatar preserved (same asset, same BoxFit.contain);
//   · microphone end-to-end + cancel + empty + friendly error;
//   · casual talk ("Olá") reaches the model without requiring C1/C3/C2.

/// No-op module port (never queried — proves C2 is not required for casual).
class _EmptyModuleQueryPort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    return PlayModuleQueryResult(
      module: request.module,
      kind: PlayModuleQueryResultKind.notFound,
    );
  }
}

class _FakeModelPort implements AssistantModelProviderPort {
  _FakeModelPort({this.failMode = _ModelFailMode.none});

  final _ModelFailMode failMode;
  final List<AssistantModelRequest> requests = [];

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    requests.add(request);
    if (failMode == _ModelFailMode.structuredError) {
      return AssistantModelResponse(
        id: 'err-1',
        providerId: 'fake',
        modelId: 'fake-model',
        content: '',
        createdAt: _at,
        error: const AssistantModelError(
          code: 'provider_unavailable',
          message: 'erro simulado',
          retryable: true,
        ),
      );
    }
    if (failMode == _ModelFailMode.throws) {
      throw Exception('falha de conexão simulada');
    }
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

enum _ModelFailMode { none, structuredError, throws }

/// Assinatura textual única do fallback conversacional (C5.5).
const casualIdentity = 'Sou o DJ PRO AI, o assistente do OPPER PRO';

/// Pipeline de conversa casual com o modelo indisponível (falha simulada) e
/// port de módulo vazio — prova que conversas casuais não dependem do ERP.
PlayLocalPipeline _casualPipeline(_ModelFailMode failMode) {
  final modulePort = _EmptyModuleQueryPort();
  return PlayLocalPipeline(
    capabilities: AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
      canPlayDiagnosticSurfaces: false,
    ),
    moduleQueryPort: modulePort,
    modelOrchestrator: LocalPlayModelOrchestrator(
      port: _FakeModelPort(failMode: failMode),
      moduleQueryPort: modulePort,
    ),
  );
}

final DateTime _at = DateTime.utc(2026, 7, 23, 12);

PlayEvidenceExplorerResult _evidenceResult() {
  final bundle = PlayEvidenceBundle(
    id: 'peb|c55',
    messageId: 'p-1',
    correlationId: 'corr-1',
    groups: [
      PlayEvidenceGroup(
        id: 'peg|1',
        section: const PlayEvidenceSectionRef(
          id: 'summary',
          kind: PlayResponseSectionKind.summary,
          displayOrder: 0,
        ),
        items: [
          PlayEvidenceItem(
            id: 'pev|0',
            originalEvidenceId: 'er|0',
            source: const PlayEvidenceSourceRef(
              sourceType: 'playContext.summary',
              sourceId: '',
              label: 'Contexto da sessão',
            ),
            sections: const [
              PlayEvidenceSectionRef(
                id: 'summary',
                kind: PlayResponseSectionKind.summary,
                displayOrder: 0,
              ),
            ],
            classification: PlayEvidenceClassification.fact,
            description: 'Evidência demonstrativa para o teste C5.5',
            evidenceAvailability: PlayEvidenceAvailability.available,
            link: const PlayEvidenceLink(
              availability: PlayEvidenceLinkAvailability.unavailable,
            ),
          ),
        ],
      ),
    ],
    limitations: const [],
    duplicateEvidenceCollapsed: 0,
    unavailableSourceCount: 0,
    linkIntentCount: 0,
  );
  return PlayEvidenceExplorerResult(
    status: PlayEvidenceExplorerStatus.available,
    bundle: bundle,
    observation: const PlayEvidenceExplorerObservation(
      evidenceBundlesBuilt: 1,
      evidenceGroupsBuilt: 1,
      evidenceItemsBuilt: 1,
      duplicateEvidenceCollapsed: 0,
      linkIntentsEmitted: 0,
      unavailableSources: 0,
      evidenceFallbacks: 0,
    ),
  );
}

PlayGuidedFollowUpsResult _guidedFollowUpsResult() {
  final followUp = PlayGuidedFollowUp(
    messageId: 'p-1',
    kind: PlayGuidedFollowUpKind.narrowDecisionScope,
    triggers: const [
      PlayGuidedFollowUpTrigger(
        source: PlayGuidedFollowUpTriggerSource.noEvidence,
      ),
    ],
    priorityRank:
        PlayGuidedFollowUpKind.narrowDecisionScope.defaultPriorityRank,
  );
  final set = PlayGuidedFollowUpsSet(
    id: 'pgfu|c55',
    messageId: 'p-1',
    correlationId: 'corr-1',
    items: [followUp],
    duplicatesCollapsed: 0,
  );
  return PlayGuidedFollowUpsResult(
    status: PlayGuidedFollowUpsStatus.available,
    followUps: set,
    observation: const PlayGuidedFollowUpsObservation(
      guidedFollowUpSetsBuilt: 1,
      guidedFollowUpsBuilt: 1,
      guidedFollowUpDuplicatesCollapsed: 0,
      guidedFollowUpLimitedSets: 0,
      guidedFollowUpEmptySets: 0,
      guidedFollowUpFallbacks: 0,
    ),
  );
}

PlayMessageViewModel _diagnosticMessage({String text = 'resposta'}) {
  return PlayMessageViewModel(
    id: 'p-1',
    role: PlayMessageRole.play,
    text: text,
    createdAt: _at,
    confidenceLabel: 'Baixa confiança',
    evidenceExplorer: _evidenceResult(),
    guidedFollowUps: _guidedFollowUpsResult(),
  );
}

/// Fake speech port (mic) — deterministic events for end-to-end tests.
class _FakeSpeechPort implements PlayLocalSpeechPort {
  final _controller = StreamController<PlayLocalSpeechEvent>.broadcast();
  final started = <String>[];
  final finished = <String>[];
  final cancelled = <String>[];
  bool failStart = false;
  Exception? startError;
  bool platformSupported = true;

  @override
  bool get isPlatformSupported => platformSupported;

  @override
  Stream<PlayLocalSpeechEvent> get events => _controller.stream;

  @override
  Future<PlayLocalSpeechProbeResult> probe() async =>
      PlayLocalSpeechProbeResult(
        supported: platformSupported,
        localeId: PlayLocalSpeechLimits.localeId,
        recognizerAvailable: platformSupported,
        supportsOnDeviceRecognition: platformSupported,
      );

  @override
  Future<void> start({required String sessionId}) async {
    if (failStart) {
      throw startError ??
          const PlayLocalSpeechPermissionDeniedException(
            PlayLocalSpeechLimits.permissionDeniedPt,
          );
    }
    started.add(sessionId);
    _controller.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: PlayLocalSpeechEventType.started,
      ),
    );
  }

  @override
  Future<void> finish({required String sessionId}) async {
    finished.add(sessionId);
  }

  @override
  Future<void> cancel({required String sessionId}) async {
    cancelled.add(sessionId);
    _controller.add(
      PlayLocalSpeechEvent(
        sessionId: sessionId,
        type: PlayLocalSpeechEventType.cancelled,
      ),
    );
  }

  @override
  Future<void> disposeSession() async {
    await _controller.close();
  }

  void emit(PlayLocalSpeechEvent event) => _controller.add(event);
}

AssistantCapabilities _normalCaps({bool speech = false}) =>
    AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: false,
      canPlayDiagnosticSurfaces: false,
      canPlayLocalSpeechInput: speech,
      canPlayLocalPhotoAttach: false,
    );

void main() {
  final now = DateTime.utc(2026, 7, 23, 12);
  DateTime clock() => now;

  group('C5.5 — uma única tela', () {
    testWidgets(
      'estado inicial preservado (saudação, robô, composer)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlayWorkspacePanel(capabilities: _normalCaps()),
            ),
          ),
        );
        // O painel sozinho não tem cabeçalho (ele vive na PlayPage): a
        // abertura começa na saudação, como na referência.
        expect(
          find.text(
            PlayConversationController.welcomeGreetingAt(DateTime.now()),
          ),
          findsOneWidget,
        );
        expect(find.text(PlayConversationController.welcomePrompt), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        // A abertura da prancha oficial é o robô: sem cartões de atalho.
        expect(find.text('AGENDA'), findsNothing);
        expect(find.text('ORÇAMENTOS'), findsNothing);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image.toString().contains('dj_pro_ai.png') &&
                w.fit == BoxFit.contain,
          ),
          findsWidgets,
        );
      },
    );

    testWidgets('após a primeira mensagem: mesma tela, sem painéis nem abas', (
      tester,
    ) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Consultar estado');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      // Conversa presente na mesma página.
      expect(controller.messages, isNotEmpty);
      // Sem abas/painéis de diagnóstico.
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Painéis'), findsNothing);
      expect(find.textContaining('Operational Intelligence'), findsNothing);
      // Composer permanece fixo.
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  group('C5.5 — cards de diagnóstico ocultos na conversa normal', () {
    testWidgets('flag off: badge de confiança e evidências não aparecem', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayMessageBubble(
              message: _diagnosticMessage(),
              showDiagnosticSurfaces: false,
            ),
          ),
        ),
      );
      expect(find.text('Baixa confiança'), findsNothing);
      expect(find.textContaining('Ver evidências'), findsNothing);
      // Guided follow-up chip oculto na conversa normal.
      expect(
        find.text('Qual decisão ou parte do resumo você quer priorizar agora?'),
        findsNothing,
      );
      // O texto da resposta continua visível.
      expect(find.text('resposta'), findsOneWidget);
    });

    testWidgets(
      'flag on: badge e evidências aparecem (preservação p/ testes)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlayMessageBubble(
                message: _diagnosticMessage(),
                showDiagnosticSurfaces: true,
              ),
            ),
          ),
        );
        expect(find.text('Baixa confiança'), findsOneWidget);
        expect(find.textContaining('Ver evidências'), findsOneWidget);
        // Chip de guided follow-up preservado quando flag ativa.
        expect(
          find.text(
            'Qual decisão ou parte do resumo você quer priorizar agora?',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('C5.5 — composer premium (teclado)', () {
    testWidgets('Enter envia exatamente uma vez', (tester) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      // Uma pergunta + uma resposta = 2 mensagens; sem duplicação.
      final userCount = controller.messages
          .where((m) => m.role == PlayMessageRole.user)
          .length;
      expect(userCount, 1);
      expect(controller.messages.length, 2);
    });

    testWidgets('Shift+Enter insere nova linha e não envia', (tester) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      final textField = find.byType(TextField);
      await tester.enterText(textField, 'linha um');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();

      expect(controller.messages, isEmpty);
      final editor = tester.widget<TextField>(textField);
      expect(editor.controller!.text, contains('\n'));
    });
  });

  group('C5.5/C5.7 — microfone premium integrado ao composer', () {
    testWidgets('permissão → gravação → transcrição → composer → envio', (
      tester,
    ) async {
      final port = _FakeSpeechPort();
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      expect(port.started, hasLength(1));
      // C5.7 — composer único com waveform: nenhum controle de gravação.
      expect(find.text('Finalizar fala'), findsNothing);
      expect(find.text('Cancelar fala'), findsNothing);
      expect(find.text('Você está me escutando'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.mic), findsOneWidget);

      // Transcrição final → composer preenchido (fluxo de espera: sem enviar).
      port.emit(
        PlayLocalSpeechEvent(
          sessionId: port.started.single,
          type: PlayLocalSpeechEventType.finalResult,
          text: 'Quais compromissos tenho amanhã?',
        ),
      );
      await tester.pump();
      final composer = tester.widget<TextField>(find.byType(TextField));
      expect(composer.controller!.text, contains('Quais compromissos'));

      // Envio → resposta na conversa.
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(controller.messages, isNotEmpty);
    });

    testWidgets('C5.7 waveform e mic ativo durante a captura, sem segunda '
        'tela nem textos de gravação', (tester) async {
      tester.view.physicalSize = const Size(480, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final port = _FakeSpeechPort();
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      // O campo dá lugar ao waveform dentro do próprio composer (uma peça).
      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.mic), findsOneWidget);
      // Durante a captura o disco de envio é o "concluir" (check): a seta
      // pertence apenas ao estado de repouso do composer.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);
      // Sem overflow mesmo em janela pequena durante a captura.
      expect(tester.takeException(), isNull);
      // Sem mensagens explicativas de gravação.
      for (final term in [
        'Finalizar fala',
        'Cancelar fala',
        'Você está me escutando',
        'Fale agora',
      ]) {
        expect(find.text(term), findsNothing, reason: term);
      }
      // Encerra a captura para liberar os timers de fala do teste.
      await controller.cancelLocalSpeech();
      await tester.pump();
      expect(controller.isSpeechBusy, isFalse);
    });

    testWidgets('C5.7 seta de envio conclui captura, transcreve e envia', (
      tester,
    ) async {
      final port = _FakeSpeechPort();
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      final session = port.started.single;

      // O disco de envio é o controle principal de conclusão. Durante a
      // captura ele se apresenta como "Concluir e enviar" (glifo de check),
      // então o alvo é o tooltip — a seta só existe em repouso.
      await tester.tap(find.byTooltip('Concluir e enviar'));
      await tester.pump();
      expect(
        controller.speechStatus,
        PlayLocalSpeechUiStatus.processingFinalResult,
      );

      port.emit(
        PlayLocalSpeechEvent(
          sessionId: session,
          type: PlayLocalSpeechEventType.finalResult,
          text: 'bom dia',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(controller.messages, isNotEmpty);
      final msg = controller.messages.first;
      expect(msg.role, PlayMessageRole.user);
      expect(msg.text, contains('bom dia'));
      // Composer voltou ao estado normal.
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('cancelamento durante a gravação (mic de novo) não gera erro', (
      tester,
    ) async {
      final port = _FakeSpeechPort();
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      expect(port.cancelled, hasLength(1));
      expect(controller.speechStatus, PlayLocalSpeechUiStatus.cancelled);
      expect(controller.speechErrorMessage, isNull);
    });

    testWidgets('gravação vazia: erro amigável sem diagnóstico técnico', (
      tester,
    ) async {
      final port = _FakeSpeechPort();
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      port.emit(
        PlayLocalSpeechEvent(
          sessionId: port.started.single,
          type: PlayLocalSpeechEventType.noSpeech,
        ),
      );
      await tester.pump();

      expect(
        find.text(PlayLocalSpeechLimits.noSpeechDetectedPt),
        findsOneWidget,
      );
      final error = controller.speechErrorMessage ?? '';
      expect(error.toLowerCase(), isNot(contains('http')));
      expect(error.toLowerCase(), isNot(contains('provider')));
      expect(error.toLowerCase(), isNot(contains('exception')));
      expect(error.toLowerCase(), isNot(contains('token')));
    });

    testWidgets('C5.7 gravação vazia pela seta: não envia e permite retry', (
      tester,
    ) async {
      final port = _FakeSpeechPort();
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      final session = port.started.single;

      // Conclusão pela mesma peça de envio (em captura: "Concluir e enviar").
      await tester.tap(find.byTooltip('Concluir e enviar'));
      await tester.pump();
      port.emit(
        PlayLocalSpeechEvent(
          sessionId: session,
          type: PlayLocalSpeechEventType.noSpeech,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Nada é enviado; mensagem elegante integrada ao composer.
      expect(controller.messages, isEmpty);
      expect(
        find.text(PlayLocalSpeechLimits.noSpeechDetectedPt),
        findsOneWidget,
      );

      // Nova tentativa permitida.
      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      expect(port.started, hasLength(2));

      // Encerra a nova captura para liberar os timers de fala do teste.
      await controller.cancelLocalSpeech();
      await tester.pump();
      expect(controller.isSpeechBusy, isFalse);
    });

    testWidgets('permissão negada: erro amigável, sem termos técnicos', (
      tester,
    ) async {
      final port = _FakeSpeechPort()..failStart = true;
      final controller = PlayConversationController(
        capabilities: _normalCaps(speech: true),
        speechPort: port,
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(speech: true),
              controller: controller,
              speechPort: port,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('play_local_speech_start')));
      await tester.pump();
      await tester.pump();

      expect(
        find.text(PlayLocalSpeechLimits.permissionDeniedPt),
        findsOneWidget,
      );
      final error = controller.speechErrorMessage ?? '';
      expect(error.toLowerCase(), isNot(contains('http')));
      expect(error.toLowerCase(), isNot(contains('provider')));
      expect(error.toLowerCase(), isNot(contains('exception')));
      expect(error.toLowerCase(), isNot(contains('status')));
      expect(error.toLowerCase(), isNot(contains('token')));
      expect(error.toLowerCase(), isNot(contains('timeout')));
    });
  });

  group('C5.5 — conversa casual chega ao DeepSeek', () {
    test('"Olá" atinge o modelo sem exigir C1/C3/C2', () async {
      final modelPort = _FakeModelPort();
      final modulePort = _EmptyModuleQueryPort();
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canPlayModelContext: true,
          canPlayDiagnosticSurfaces: false,
        ),
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
        ),
      );

      final result = await pipeline.process('Olá');

      expect(result.modelReplyUsed, isTrue);
      expect(result.replyText, contains('Resposta real do modelo'));
      expect(modelPort.requests, hasLength(1));
      // C2 não foi consultado — conversa casual não depende do ERP.
      expect(modulePort.requests, isEmpty);
    });

    test('falha do modelo em conversa casual → fallback conversacional natural '
        'sem diagnóstico e sem relatório estrutural', () async {
      final modelPort = _FakeModelPort(failMode: _ModelFailMode.throws);
      final modulePort = _EmptyModuleQueryPort();
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canPlayModelContext: true,
          canPlayDiagnosticSurfaces: false,
        ),
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
        ),
      );

      final result = await pipeline.process('Olá');

      expect(result.modelReplyUsed, isFalse);
      expect(result.replyText.trim(), isNotEmpty);
      // Identidade conversacional do DJ PRO no fallback casual.
      expect(result.replyText, contains(casualIdentity));
      // Nenhum detalhe técnico no chatbox.
      expect(result.replyText.toLowerCase(), isNot(contains('http')));
      expect(result.replyText.toLowerCase(), isNot(contains('provider')));
      expect(result.replyText.toLowerCase(), isNot(contains('exception')));
      // Nenhuma string do relatório operacional/estrutural em conversa casual.
      expect(result.replyText, isNot(contains('Interpretei como intenção')));
      expect(result.replyText, isNot(contains('Limitações de contexto')));
      expect(result.replyText, isNot(contains('Fontes presentes')));
      expect(result.replyText, isNot(contains('Nenhuma ação automática')));
    });

    test(
      'casual: "bom dia" com modelo indisponível → fallback conversacional',
      () async {
        final result = await _casualPipeline(
          _ModelFailMode.throws,
        ).process('bom dia');
        expect(result.modelReplyUsed, isFalse);
        expect(result.replyText, contains(casualIdentity));
        expect(result.replyText, isNot(contains('Interpretei como intenção')));
        expect(result.replyText, isNot(contains('Limitações de contexto')));
        expect(result.replyText, isNot(contains('Fontes presentes')));
        expect(result.replyText, isNot(contains('Nenhuma ação automática')));
      },
    );

    test(
      'casual: "como você está?" com modelo indisponível → conversa natural',
      () async {
        final result = await _casualPipeline(
          _ModelFailMode.throws,
        ).process('como você está?');
        expect(result.modelReplyUsed, isFalse);
        expect(result.replyText, contains(casualIdentity));
        expect(result.replyText, isNot(contains('Interpretei como intenção')));
        expect(result.replyText, isNot(contains('Limitações de contexto')));
      },
    );

    test('casual: "me ajuda com uma ideia?" com modelo indisponível → '
        'conversa natural', () async {
      final result = await _casualPipeline(
        _ModelFailMode.throws,
      ).process('me ajuda com uma ideia?');
      expect(result.modelReplyUsed, isFalse);
      expect(result.replyText, contains(casualIdentity));
      expect(result.replyText, isNot(contains('Interpretei como intenção')));
      expect(result.replyText, isNot(contains('Fontes presentes')));
    });

    test(
      'operacional: "crie um orçamento para um casamento" preserva createQuote '
      '— nunca capturado pelo fallback casual',
      () async {
        final result = await _casualPipeline(
          _ModelFailMode.throws,
        ).process('crie um orçamento para um casamento');
        expect(result.replyText, isNot(contains(casualIdentity)));
        expect(result.replyText, isNot(contains('intenção não identificada')));
        expect(result.replyText.toLowerCase(), contains('orçamento'));
      },
    );

    test(
      'operacional: "me ajude com um orçamento" preserva contexto de orçamento',
      () async {
        final result = await _casualPipeline(
          _ModelFailMode.throws,
        ).process('me ajude com um orçamento');
        expect(result.replyText, isNot(contains(casualIdentity)));
        expect(result.replyText.toLowerCase(), contains('orçamento'));
      },
    );

    test(
      'operacional: "o que temos na agenda hoje?" preserva fluxo de agenda',
      () async {
        final result = await _casualPipeline(
          _ModelFailMode.throws,
        ).process('o que temos na agenda hoje?');
        expect(result.replyText, isNot(contains(casualIdentity)));
        expect(result.replyText, isNot(contains('intenção não identificada')));
      },
    );
  });

  group('C5.6 — UX final do PLAY (chat fullscreen)', () {
    testWidgets('1 tela inicial permanece intacta (AppBar + estado vazio)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: PlayPage(capabilities: _normalCaps())),
      );
      expect(find.text('DJ PRO AI'), findsWidgets);
      // Cabeçalho aprovado: identidade + presença, sem marca solta no topo.
      expect(find.byType(DjProOnlineIndicator), findsOneWidget);
      expect(find.byKey(const Key('dj_pro_header_logo')), findsNothing);
      expect(find.text('Online'), findsOneWidget);
      expect(find.text(PlayConversationController.welcomePrompt), findsOneWidget);
      // A abertura da prancha oficial não tem cartões de atalho.
      expect(find.text('AGENDA'), findsNothing);
      expect(find.text('ORÇAMENTOS'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets(
      '2/3/4/5 primeira mensagem: hero/quick cards somem e header mínimo aparece',
      (tester) async {
        final controller = PlayConversationController(
          capabilities: _normalCaps(),
          clock: clock,
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlayWorkspacePanel(
                capabilities: _normalCaps(),
                controller: controller,
              ),
            ),
          ),
        );
        expect(find.text(PlayConversationController.welcomePrompt), findsOneWidget);
        expect(find.text('AGENDA'), findsNothing);

        await tester.enterText(find.byType(TextField), 'Olá');
        await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();

        // Saudação e herói da tela inicial desaparecem.
        expect(find.text(PlayConversationController.welcomePrompt), findsNothing);
        expect(find.text('AGENDA'), findsNothing);
        expect(find.text('ORÇAMENTOS'), findsNothing);
        // Header mínimo da conversa permanece.
        expect(find.text('DJ PRO AI'), findsOneWidget);
        expect(find.byTooltip('Limpar conversa'), findsOneWidget);
      },
    );

    testWidgets('6 avatar pequeno (40-48px) somente nas respostas da IA', (
      tester,
    ) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      final avatarFinder = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image.toString().contains('dj_pro_ai.png') &&
            w.fit == BoxFit.contain,
      );
      // Apenas o mini avatar (o hero da tela inicial sumiu).
      expect(avatarFinder, findsOneWidget);
      final size = tester.getSize(avatarFinder);
      expect(size.width, greaterThanOrEqualTo(40));
      expect(size.width, lessThanOrEqualTo(48));
      expect(size.height, lessThanOrEqualTo(48));
      // O avatar está ao lado da resposta da IA (bubble do role play).
      final playBubble = find.ancestor(
        of: avatarFinder,
        matching: find.byType(PlayMessageBubble),
      );
      expect(playBubble, findsOneWidget);
    });

    testWidgets('7 mensagens da IA com texto em 16px', (tester) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      final replyText = controller.messages
          .firstWhere((m) => m.role == PlayMessageRole.play)
          .text;
      final replyWidget = tester.widget<Text>(
        find.text(replyText, findRichText: false),
      );
      expect(replyWidget.style?.fontSize, 16);
      expect(replyWidget.style?.height, 1.5);
    });

    testWidgets('8 composer usa "Pergunte ao DJ PRO AI..."', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: _normalCaps())),
        ),
      );
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
    });

    testWidgets('9 composer largura limitada e centralizada durante conversa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      final composer = find.byType(PlayComposer);
      final size = tester.getSize(composer);
      expect(size.width, lessThanOrEqualTo(760));
      expect(size.width, greaterThan(300));
      final centerX = tester.getCenter(composer).dx;
      expect((centerX - 720).abs(), lessThan(20));
    });

    testWidgets('10 Enter envia exatamente uma vez', (tester) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      final userCount = controller.messages
          .where((m) => m.role == PlayMessageRole.user)
          .length;
      expect(userCount, 1);
      expect(controller.messages.length, 2);
    });

    testWidgets('11 Shift+Enter cria nova linha e não envia', (tester) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      final textField = find.byType(TextField);
      await tester.enterText(textField, 'linha um');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();

      expect(controller.messages, isEmpty);
      final editor = tester.widget<TextField>(textField);
      expect(editor.controller!.text, contains('\n'));
    });

    testWidgets('12 scroll termina na última mensagem (última visível)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 420);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );

      // Mensagens longas para gerar scroll.
      for (var i = 0; i < 4; i++) {
        await tester.enterText(
          find.byType(TextField),
          'Pergunta longa $i — ' * 20,
        );
        await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();
      }

      final scrollFinder = find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      final scrollable = tester.state<ScrollableState>(scrollFinder);
      final position = scrollable.position;
      expect(position.maxScrollExtent, greaterThan(0));
      expect(position.pixels, position.maxScrollExtent);
    });

    testWidgets('13 limpar conversa retorna à tela inicial (AppBar + herói)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: PlayPage(capabilities: _normalCaps())),
      );
      expect(find.byType(DjProOnlineIndicator), findsOneWidget);
      expect(find.text(PlayConversationController.welcomePrompt), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      // Durante a conversa: hero e subtítulo somem (a identificação do
      // cabeçalho continua, ela é fixa na tela).
      expect(find.text(PlayConversationController.welcomePrompt), findsNothing);
      expect(find.text('Online'), findsOneWidget);

      await tester.tap(find.byTooltip('Limpar conversa'));
      await tester.pump();
      await tester.pumpAndSettle();

      // Tela inicial aprovada volta integralmente.
      expect(find.text(PlayConversationController.welcomePrompt), findsOneWidget);
      expect(find.text('AGENDA'), findsNothing);
      expect(find.byType(DjProOnlineIndicator), findsOneWidget);
    });

    testWidgets('14 nenhum card diagnóstico na conversa normal', (
      tester,
    ) async {
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Olá');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Baixa confiança'), findsNothing);
      expect(find.textContaining('Ver evidências'), findsNothing);
      expect(find.textContaining('Rastreabilidade'), findsNothing);
      expect(find.textContaining('Revisar uso de IA'), findsNothing);
      expect(
        find.text('Qual decisão ou parte do resumo você quer priorizar agora?'),
        findsNothing,
      );
    });

    testWidgets('16 sem overflow em janela pequena com conversa ativa', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(480, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = PlayConversationController(
        capabilities: _normalCaps(),
        clock: clock,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: _normalCaps(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(
        find.byType(TextField),
        'Uma pergunta bastante longa para preencher a largura da janela '
        'pequena sem causar overflow horizontal em momento algum.',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byTooltip('Falar com o DJ PRO AI'), findsNothing);
    });
  });
}
