import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayGroundedContextPackResult _gready(String messageId) {
  final identity = playGroundedOpaqueSourceIdentity('024w|$messageId');
  final ref = PlayGroundedContextSourceRef(
    sourceKind: PlayGroundedContextSourceKind.response,
    associationKind: PlayGroundedContextAssociationKind.none,
    opaqueSourceIdentity: identity,
    opaqueEvidenceKeys: const [],
    consulted: false,
  );
  final pack = PlayGroundedContextPack(
    playMessageId: messageId,
    correlationId: 'c1',
    integrityReportId:
        'ptir|${playGroundedContextStableDigest('024w|ptir|$messageId')}',
    entries: [
      PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'alpha fact widget',
        truncated: false,
        opaqueSourceKeys: [ref.opaqueKey],
        opaqueEvidenceKeys: const [],
      ),
    ],
    sources: [PlayGroundedContextSource(ref: ref)],
    truncatedEntries: 0,
    truncatedByBudget: 0,
    materialSanitizations: 0,
    duplicatesCollapsed: 0,
    continuityRejected: 0,
    sourcesExcludedByBudget: 0,
  );
  return PlayGroundedContextPackResult(
    status: PlayGroundedContextPackStatus.ready,
    pack: pack,
    observation: const PlayGroundedContextPackObservation(
      packsBuilt: 1,
      entriesBuilt: 1,
      scalarsTotal: 1,
      truncatedEntries: 0,
      truncatedByBudget: 0,
      duplicatesCollapsed: 0,
      continuityRejected: 0,
      materialSanitizations: 0,
      sourcesIncluded: 1,
      sourcesExcludedByBudget: 0,
      integrityBlocked: 0,
      prerequisitesBlocked: 0,
      fallbacks: 0,
    ),
  );
}

class _Pipe024W extends PlayLocalPipeline {
  _Pipe024W({required super.capabilities});

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final id = playMessageId ?? 'p-1';
    final pack = _gready(id);
    final proj = const PlayAiConsentPackProjectionAdapter().project(
      pack,
      playMessageId: id,
      correlationId: 'c1',
    );
    final ai =
        LocalPlayAiConsentFacade(
          canPlayAiConsent: capabilities.canPlayAiConsent,
        ).prepareDisclosure(
          PlayAiConsentPrepareInput(
            playMessageId: id,
            correlationId: 'c1',
            projection: proj,
            destination: PlayAiConsentDestination.localMock(),
          ),
        );
    return PlayPipelineResult(
      replyText: 'ok-play-reply',
      intentType: AssistantIntentType.unknown,
      toolId: 'none',
      correlationId: 'c1',
      groundedContextPack: pack,
      aiConsent: ai,
    );
  }
}

PlayAuthorizedLocalExecutionObservation _obs() =>
    const PlayAuthorizedLocalExecutionObservation(
      localExecutionAttempts: 1,
      providerHealthChecks: 1,
      providerInvocations: 1,
      localExecutionConsentsConsumed: 1,
      localExecutionsCompleted: 1,
      localExecutionProviderFailures: 0,
      localExecutionTimeouts: 0,
      localExecutionStaleDiscarded: 0,
      localExecutionDoubleClicksBlocked: 0,
      localExecutionFallbacks: 0,
      localExecutionPromptBudgetExceeded: 0,
      localExecutionRequestBuildFailures: 0,
      localExecutionProviderUnavailable: 0,
      localExecutionDestinationUnsupported: 0,
    );

PlayAuthorizedLocalExecutionResult _completedResult() {
  final output = PlayAuthorizedLocalExecutionOutput(
    rawContent: 'texto mock',
    planId: 'paep|aaaaaaaaaaaaaaaa',
    requestContentDigest: 'bbbbbbbbbbbbbbbb',
  );
  final record = PlayAuthorizedLocalExecutionRecord(
    planId: 'paep|aaaaaaaaaaaaaaaa',
    messageId: 'm1',
    requestContentDigest: 'bbbbbbbbbbbbbbbb',
    promptScalarCount: 10,
    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
    consentConsumed: true,
    providerInvoked: true,
    timeout: false,
    consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
      'paic|cccccccccccccccc',
    ),
    outputId: output.id,
  );
  return PlayAuthorizedLocalExecutionResult(
    status: PlayAuthorizedLocalExecutionStatus.completed,
    record: record,
    output: output,
    observation: _obs(),
  );
}

void main() {
  testWidgets('001 badge MOCK e sucesso oficial', (tester) async {
    final result = _completedResult();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            integrityCapEnabled: false,
            result: result,
          ),
        ),
      ),
    );
    expect(find.text('MOCK — não é IA real'), findsOneWidget);
    expect(find.text('Simulação local concluída'), findsOneWidget);
    expect(find.text('texto mock'), findsOneWidget);
    expect(find.text('Executar modelo local (mock)'), findsNothing);
  });

  testWidgets('002 CTA oficial label no VM', (tester) async {
    expect(
      PlayAiConsentViewModel.executeLocalLabelPt,
      'Executar simulação local',
    );
    expect(
      PlayAiConsentViewModel.executingLocalLabelPt,
      'Executando simulação local…',
    );
  });

  testWidgets('003 falha mostra texto oficial', (tester) async {
    final record = PlayAuthorizedLocalExecutionRecord(
      planId: 'paep|aaaaaaaaaaaaaaaa',
      messageId: 'm1',
      requestContentDigest: 'bbbbbbbbbbbbbbbb',
      promptScalarCount: 10,
      outcomeKind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      consentConsumed: true,
      providerInvoked: true,
      timeout: false,
      consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
        'paic|cccccccccccccccc',
      ),
    );
    final result = PlayAuthorizedLocalExecutionResult(
      status: PlayAuthorizedLocalExecutionStatus.providerFailure,
      record: record,
      observation: _obs(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayAuthorizedLocalExecutionOutputPanel(
            integrityCapEnabled: false,
            result: result,
          ),
        ),
      ),
    );
    expect(
      find.text('Não foi possível concluir a simulação local.'),
      findsOneWidget,
    );
    expect(find.text('Uma nova autorização será necessária.'), findsOneWidget);
  });

  testWidgets('004 debug panel integrated cap off', (tester) async {
    tester.view.physicalSize = const Size(1100, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final caps = AssistantCapabilities.localPlayUi().copyWith(
      canPlayAuthorizedLocalModelExecution: true,
      canPlayAuthorizedLocalModelExecutionDebug: false,
    );
    final controller = PlayConversationController(
      capabilities: caps,
      pipeline: _Pipe024W(capabilities: caps),
      clock: () => DateTime.utc(2026, 7, 25),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 1200,
            child: PlayWorkspacePanel(
              controller: controller,
              capabilities: caps,
            ),
          ),
        ),
      ),
    );
    await controller.send('seed');
    await tester.pumpAndSettle();
    final id = controller.messages
        .lastWhere((m) => m.role == PlayMessageRole.play)
        .id;
    // Patch execution result onto message via execute path would need grant;
    // bubble integration: inject by re-sending is heavy — use message list after
    // preparing a completed result through controller execute.
    controller.grantAiConsentOnce(messageId: id);
    controller.prepareConsentedAiRequest(messageId: id);
    await controller.executeAuthorizedLocalModel(messageId: id);
    await tester.pumpAndSettle();
    expect(find.text('PLAY Authorized Local Execution Debug'), findsNothing);
    controller.dispose();
  });

  testWidgets('005 debug panel integrated cap on', (tester) async {
    tester.view.physicalSize = const Size(1100, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final caps = AssistantCapabilities.localPlayUi().copyWith(
      canPlayAuthorizedLocalModelExecution: true,
      canPlayAuthorizedLocalModelExecutionDebug: true,
    );
    final controller = PlayConversationController(
      capabilities: caps,
      pipeline: _Pipe024W(capabilities: caps),
      clock: () => DateTime.utc(2026, 7, 25),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 900,
            height: 1200,
            child: PlayWorkspacePanel(
              controller: controller,
              capabilities: caps,
            ),
          ),
        ),
      ),
    );
    await controller.send('seed');
    await tester.pumpAndSettle();
    final id = controller.messages
        .lastWhere((m) => m.role == PlayMessageRole.play)
        .id;
    controller.grantAiConsentOnce(messageId: id);
    controller.prepareConsentedAiRequest(messageId: id);
    await controller.executeAuthorizedLocalModel(messageId: id);
    await tester.pumpAndSettle();
    expect(find.text('PLAY Authorized Local Execution Debug'), findsWidgets);
    expect(find.textContaining('consumedReceiptKey:'), findsWidgets);
    expect(find.textContaining('paic|'), findsNothing);
    expect(find.textContaining('texto mock'), findsNothing);
    controller.dispose();
  });

  testWidgets('006 aviso determinístico visível com CTA', (tester) async {
    final model = PlayAiConsentViewModel(
      enabled: true,
      canExecuteLocalModel: true,
      showPreparedBanner: true,
      providerLabel: 'Local Mock',
      modelLabel: 'mock-text-v1',
      isExternal: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlayAiConsentTransparencyDialog(model: model)),
      ),
    );
    expect(
      find.text(
        'Teste local determinístico — nenhuma IA remota será contatada.',
      ),
      findsOneWidget,
    );
    expect(find.text('Executar simulação local'), findsOneWidget);
    expect(find.textContaining('IA real'), findsNothing);
    expect(find.textContaining('OpenAI'), findsNothing);
    expect(find.textContaining('GPT'), findsNothing);
  });
}
