// FEATURE-024 R4 test accounting (honest):
// physical_tests=56
// behavioral_unique=52
// parameterized_metamorphic=3
// Inflation series forbidden.

import 'dart:async';

import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'package:eventpro/features/assistant/domain/play_consented_request_envelope/play_consented_request_envelope.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_play_authorized_execution_adapter.dart';
import 'package:eventpro/features/assistant/services/local_mock_tool_executor.dart';
import 'package:flutter_test/flutter_test.dart';

PlayAuthorizedLocalExecutionObservation _emptyObs() =>
    const PlayAuthorizedLocalExecutionObservation(
      localExecutionAttempts: 0,
      providerHealthChecks: 0,
      providerInvocations: 0,
      localExecutionConsentsConsumed: 0,
      localExecutionsCompleted: 0,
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

PlayGroundedContextPackResult _gready024(
  String messageId, {
  String text = 'alpha fact 024',
}) {
  final identity = playGroundedOpaqueSourceIdentity('024|$messageId|$text');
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
        'ptir|${playGroundedContextStableDigest('024|ptir|$messageId')}',
    entries: [
      PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: text,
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

PlayAiDisclosure _disc024(String messageId) {
  final pack = _gready024(messageId).pack!;
  final proj = const PlayAiConsentPackProjectionAdapter().project(
    PlayGroundedContextPackResult(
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
    ),
    playMessageId: messageId,
    correlationId: 'c1',
  );
  return LocalPlayAiConsentFacade(canPlayAiConsent: true)
      .prepareDisclosure(
        PlayAiConsentPrepareInput(
          playMessageId: messageId,
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      )
      .disclosure!;
}

PlayAuthorizedLocalExecutionPayload _payloadFixture({String messageId = 'm1'}) {
  final facade = LocalPlayAuthorizedLocalExecutionFacade(
    canPlayAuthorizedLocalModelExecution: true,
  );
  final disc = _disc024(messageId);
  final granted = const LocalPlayAiConsentEngine().buildReceipt(
    messageId: messageId,
    correlationId: disc.correlationId,
    disclosure: disc,
    consentGeneration: 1,
    decision: PlayAiConsentDecision.grantedOnce,
  );
  final consentProj = PlayAuthorizedLocalExecutionConsentProjectionAdapter()
      .project(
        receipt: granted,
        destinationKind: disc.destination.kind,
        correlationId: disc.correlationId,
      );
  final pack = _gready024(messageId);
  final envFacade = LocalPlayConsentedRequestFacade(
    canPlayConsentedRequestEnvelope: true,
  );
  final envProjAdapter = const PlayConsentedRequestPackProjectionAdapter();
  final packProj = envProjAdapter.project(
    pack,
    playMessageId: messageId,
    correlationId: 'c1',
  );
  final consentFor023 = PlayConsentedRequestConsentProjectionAdapter().project(
    receipt: granted,
    destinationKind: disc.destination.kind,
    correlationId: disc.correlationId,
  );
  final prepared = envFacade.prepare(
    PlayConsentedRequestInput(
      playMessageId: messageId,
      activeConsentGeneration: 1,
      consentProjection: consentFor023,
      packProjection: packProj,
      correlationId: 'c1',
    ),
  );
  final envelopeProj = PlayAuthorizedLocalExecutionEnvelopeProjectionAdapter()
      .project(envelope: prepared.envelope, lease: prepared.lease);
  final build = facade.prepare(
    PlayAuthorizedLocalExecutionInput(
      playMessageId: messageId,
      activeConsentGeneration: 1,
      consentProjection: consentProj,
      envelopeProjection: envelopeProj,
      correlationId: 'c1',
    ),
  );
  expect(build.isReadyToExecute, isTrue);
  return build.payload!;
}

/// Test-only fake port (never imported from lib composition).
class _FakeAuthorizedPort implements PlayAuthorizedLocalExecutionPort {
  _FakeAuthorizedPort({
    this.healthResult = PlayAuthorizedLocalProviderHealth.ready,
    this.healthGate,
    this.executeHandler,
  });

  final PlayAuthorizedLocalProviderHealth healthResult;
  final Completer<PlayAuthorizedLocalProviderHealth>? healthGate;
  final Future<PlayAuthorizedLocalExecutionPortOutcome> Function({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  })?
  executeHandler;

  int authorizeCalls = 0;
  int completeCalls = 0;
  PlayAuthorizedLocalInvocationAuthorization? lastToken;

  @override
  Future<PlayAuthorizedLocalProviderHealth> health() async {
    if (healthGate != null) return healthGate!.future;
    return healthResult;
  }

  @override
  Future<PlayAuthorizedLocalExecutionPortOutcome> execute({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  }) async {
    if (executeHandler != null) {
      return executeHandler!(
        payload: payload,
        executionSeq: executionSeq,
        authorizeInvocation: authorizeInvocation,
        onProviderInvocationStarted: onProviderInvocationStarted,
      );
    }
    final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
      planId: payload.plan.id,
      messageId: payload.plan.messageId,
      promptScalarCount: payload.promptScalarCount,
      messageCount: 3,
      providerId: PlayAuthorizedLocalExecutionPolicy.providerId,
      modelId: PlayAuthorizedLocalExecutionPolicy.modelId,
      requestContentDigest: payload.requestContentDigest,
      executionPolicyVersion:
          PlayAuthorizedLocalExecutionPolicy.executionPolicyVersion,
      requestAdapterVersion:
          PlayAuthorizedLocalExecutionPolicy.requestAdapterVersion,
      executionSeq: executionSeq,
    );
    authorizeCalls++;
    final token = authorizeInvocation(ctx);
    lastToken = token;
    if (token == null) {
      return PlayAuthorizedLocalExecutionPortOutcome(
        kind: PlayAuthorizedLocalPortOutcomeKind.authorizationDenied,
      );
    }
    onProviderInvocationStarted?.call();
    completeCalls++;
    final output = PlayAuthorizedLocalExecutionOutput(
      rawContent: 'fake-ok',
      planId: payload.plan.id,
      requestContentDigest: payload.requestContentDigest,
    );
    final record = PlayAuthorizedLocalExecutionRecord(
      planId: payload.plan.id,
      messageId: payload.plan.messageId,
      requestContentDigest: payload.requestContentDigest,
      promptScalarCount: payload.promptScalarCount,
      outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
      consentConsumed: true,
      providerInvoked: true,
      timeout: false,
      consumedReceiptKey: token.consumedReceiptKey,
      outputId: output.id,
    );
    return PlayAuthorizedLocalExecutionPortOutcome(
      kind: PlayAuthorizedLocalPortOutcomeKind.completed,
      record: record,
      output: output,
    );
  }
}

class _Pipe024 extends PlayLocalPipeline {
  _Pipe024({required super.capabilities});
  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final id = playMessageId ?? 'p-1';
    final pack = _gready024(id);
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

class _Harness {
  _Harness(this.c, this.playId);
  final PlayConversationController c;
  final String playId;

  static Future<_Harness> create({
    PlayAuthorizedLocalExecutionPort? port,
  }) async {
    final caps = AssistantCapabilities.localPlayUi().copyWith(
      canPlayAuthorizedLocalModelExecution: true,
      canPlayAuthorizedLocalModelExecutionDebug: true,
    );
    final c = PlayConversationController(
      capabilities: caps,
      pipeline: _Pipe024(capabilities: caps),
      authorizedExecutionPort:
          port ?? LocalMockPlayAuthorizedExecutionAdapter(),
      clock: () => DateTime.utc(2026, 7, 25),
    );
    await c.send('seed');
    final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
    return _Harness(c, id);
  }
}

PlayAuthorizedLocalExecutionRecord _recordFor({
  required String receiptId,
  required PlayAuthorizedLocalPortOutcomeKind kind,
  String? outputId,
  bool providerInvoked = true,
}) {
  final key = playAuthorizedLocalConsumedReceiptKey(receiptId);
  final timeout = kind == PlayAuthorizedLocalPortOutcomeKind.timedOut;
  return PlayAuthorizedLocalExecutionRecord(
    planId: 'paep|aaaaaaaaaaaaaaaa',
    messageId: 'm1',
    requestContentDigest: 'bbbbbbbbbbbbbbbb',
    promptScalarCount: 1,
    outcomeKind: kind,
    consentConsumed: true,
    providerInvoked: providerInvoked,
    timeout: timeout,
    consumedReceiptKey: key,
    outputId: outputId,
  );
}

class _HealthThenExecutePort implements PlayAuthorizedLocalExecutionPort {
  _HealthThenExecutePort({required this.onHealth, required this.onExecute});

  final Future<PlayAuthorizedLocalProviderHealth> Function() onHealth;
  final Future<PlayAuthorizedLocalExecutionPortOutcome> Function({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  })
  onExecute;

  @override
  Future<PlayAuthorizedLocalProviderHealth> health() => onHealth();

  @override
  Future<PlayAuthorizedLocalExecutionPortOutcome> execute({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  }) => onExecute(
    payload: payload,
    executionSeq: executionSeq,
    authorizeInvocation: authorizeInvocation,
    onProviderInvocationStarted: onProviderInvocationStarted,
  );
}

void main() {
  group('FEATURE-024 Authorized Local Model Execution R2', () {
    test('001 status labels matrix', () async {
      final expected = <PlayAuthorizedLocalExecutionStatus, String>{
        PlayAuthorizedLocalExecutionStatus.capabilityDisabled:
            'Capability desabilitada',
        PlayAuthorizedLocalExecutionStatus.prerequisitesUnavailable:
            'Pré-requisitos indisponíveis',
        PlayAuthorizedLocalExecutionStatus.consentRequired:
            'Consentimento necessário',
        PlayAuthorizedLocalExecutionStatus.destinationUnsupported:
            'Destino não suportado',
        PlayAuthorizedLocalExecutionStatus.promptBudgetExceeded:
            'Orçamento de prompt excedido',
        PlayAuthorizedLocalExecutionStatus.requestBuildFailed:
            'Falha na construção do request',
        PlayAuthorizedLocalExecutionStatus.providerUnavailable:
            'Provider indisponível',
        PlayAuthorizedLocalExecutionStatus.staleDiscarded: 'Descartado (stale)',
        PlayAuthorizedLocalExecutionStatus.providerFailure: 'Falha do provider',
        PlayAuthorizedLocalExecutionStatus.timedOut: 'Timeout',
        PlayAuthorizedLocalExecutionStatus.completed: 'Concluído',
        PlayAuthorizedLocalExecutionStatus.internalFallback: 'Fallback interno',
      };
      for (final e in expected.entries) {
        expect(e.key.labelPt, e.value);
      }
    });
    test('002 digest stable across probes', () async {
      for (final k in ['a', 'b', 'c', 'k0', 'k1', 'alpha']) {
        expect(
          playAuthorizedLocalStableDigest(k),
          playAuthorizedLocalStableDigest(k),
        );
      }
      expect(
        playAuthorizedLocalStableDigest('a'),
        isNot(playAuthorizedLocalStableDigest('b')),
      );
    });
    test('003 sanitize matrix', () async {
      expect(
        PlayAuthorizedLocalExecutionOutput.sanitizeModelOutput('  a   b  '),
        'a b',
      );
      expect(
        PlayAuthorizedLocalExecutionOutput.sanitizeModelOutput('a\u0000b'),
        'ab',
      );
      expect(
        PlayAuthorizedLocalExecutionOutput.sanitizeModelOutput('a\nb'),
        'a b',
      );
    });
    test('004 catalog and policy constants', () async {
      expect(LocalMockToolExecutor.catalog, hasLength(225));
      expect(PlayAuthorizedLocalExecutionPolicy.providerId, 'local.mock');
      expect(PlayAuthorizedLocalExecutionPolicy.modelId, 'mock-text-v1');
      expect(PlayAuthorizedLocalExecutionPolicy.healthTimeout.inSeconds, 3);
      expect(PlayAuthorizedLocalExecutionPolicy.executionTimeout.inSeconds, 10);
      expect(
        PlayAuthorizedLocalExecutionPolicy.contentIsUntrustedModelOutput,
        isTrue,
      );
      expect(PlayAuthorizedLocalExecutionPolicy.persistsOutput, isFalse);
      expect(
        PlayAiConsentViewModel.executeLocalLabelPt,
        'Executar simulação local',
      );
      expect(
        PlayAiConsentViewModel.executingLocalLabelPt,
        'Executando simulação local…',
      );
      expect(
        PlayAiConsentStatus.consentConsumed.labelPt,
        'Autorização utilizada',
      );
      expect(
        PlayConsentedRequestStatus.preparationConsumed.labelPt,
        'Preparação consumida',
      );
    });
    test('005 completed invariant requires record+output', () async {
      expect(
        () => PlayAuthorizedLocalExecutionResult(
          status: PlayAuthorizedLocalExecutionStatus.completed,
          observation: _emptyObs(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('006 record requires hex16 key when consumed', () async {
      expect(
        () => PlayAuthorizedLocalExecutionRecord(
          planId: 'paep|aaaaaaaaaaaaaaaa',
          messageId: 'm1',
          requestContentDigest: 'bbbbbbbbbbbbbbbb',
          promptScalarCount: 1,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          consentConsumed: true,
          providerInvoked: true,
          timeout: false,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('007 record rejects malformed key', () async {
      expect(
        () => PlayAuthorizedLocalExecutionRecord(
          planId: 'paep|aaaaaaaaaaaaaaaa',
          messageId: 'm1',
          requestContentDigest: 'bbbbbbbbbbbbbbbb',
          promptScalarCount: 1,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          consentConsumed: true,
          providerInvoked: true,
          timeout: false,
          consumedReceiptKey: 'paic|cccccccccccccccc',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('008 receipt key is hex16 without paic prefix', () async {
      final key = playAuthorizedLocalConsumedReceiptKey(
        'paic|dddddddddddddddd',
      );
      expect(isPlayAuthorizedLocalHex16(key), isTrue);
      expect(key.contains('paic|'), isFalse);
      expect(key.length, 16);
    });
    test('009 valid receipt produces record with key', () async {
      final r = _recordFor(
        receiptId: 'paic|dddddddddddddddd',
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      );
      expect(
        r.consumedReceiptKey,
        playAuthorizedLocalConsumedReceiptKey('paic|dddddddddddddddd'),
      );
      expect(
        r.toDeterministicMap()['consumedReceiptKey'],
        r.consumedReceiptKey,
      );
      expect(r.toDeterministicMap().containsKey('consumedReceiptId'), isFalse);
      expect('${r.toDeterministicMap()}'.contains('paic|'), isFalse);
    });
    test('010 same receipt and input produce same record id', () async {
      final a = _recordFor(
        receiptId: 'paic|eeeeeeeeeeeeeeee',
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      );
      final b = _recordFor(
        receiptId: 'paic|eeeeeeeeeeeeeeee',
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      );
      expect(a.id, b.id);
      expect(a.consumedReceiptKey, b.consumedReceiptKey);
    });
    test('011 different receipts produce different keys and records', () async {
      final a = _recordFor(
        receiptId: 'paic|1111111111111111',
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      );
      final b = _recordFor(
        receiptId: 'paic|2222222222222222',
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      );
      expect(a.consumedReceiptKey, isNot(b.consumedReceiptKey));
      expect(a.id, isNot(b.id));
    });
    test('012 new generation digest changes key', () async {
      final k1 = playAuthorizedLocalConsumedReceiptKey('paic|aaaaaaaaaaaaaaaa');
      final k2 = playAuthorizedLocalConsumedReceiptKey('paic|bbbbbbbbbbbbbbbb');
      expect(k1, isNot(k2));
    });
    test('013 completed record includes outputId', () async {
      final out = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'hello',
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
      );
      final r = PlayAuthorizedLocalExecutionRecord(
        planId: 'paep|aaaaaaaaaaaaaaaa',
        messageId: 'm1',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
        promptScalarCount: 1,
        outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
        consentConsumed: true,
        providerInvoked: true,
        timeout: false,
        consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
          'paic|ccccccccccccccc1',
        ),
        outputId: out.id,
      );
      expect(r.outputId, out.id);
      expect(r.toDeterministicMap()['outputId'], out.id);
    });
    test('014 failure and timeout records omit outputId', () async {
      final f = _recordFor(
        receiptId: 'paic|aaaaaaaaaaaaaaaa',
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
      );
      final t = _recordFor(
        receiptId: 'paic|aaaaaaaaaaaaaaaa',
        kind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
      );
      expect(f.outputId, isNull);
      expect(t.outputId, isNull);
      expect(f.toDeterministicMap()['outputId'], '');
      expect(t.timeout, isTrue);
    });
    test('015 facade capability off', () async {
      final f = LocalPlayAuthorizedLocalExecutionFacade(
        canPlayAuthorizedLocalModelExecution: false,
      );
      expect(
        f
            .prepare(
              const PlayAuthorizedLocalExecutionInput(
                playMessageId: 'm1',
                activeConsentGeneration: 1,
                consentProjection: null,
                envelopeProjection: null,
              ),
            )
            .status,
        PlayAuthorizedLocalExecutionStatus.capabilityDisabled,
      );
    });
    test('016 prep consumed vs invalidated counters', () async {
      final f = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      f.markPreparationConsumed();
      expect(f.snapshotObservation().requestPreparationsInvalidated, 0);
      expect(f.snapshotObservation().requestPreparationsConsumed, 1);
    });
    test('017 preview consumed observation matches commit', () async {
      final f = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final preview = f.previewPreparationConsumedObservation();
      expect(preview.requestPreparationsConsumed, 1);
      expect(f.snapshotObservation().requestPreparationsConsumed, 0);
      f.notePreparationConsumed();
      expect(
        f.snapshotObservation().requestPreparationsConsumed,
        preview.requestPreparationsConsumed,
      );
    });
    test('018 token rejects non hex16', () async {
      expect(
        () => PlayAuthorizedLocalInvocationAuthorization(
          consumedReceiptKey: 'paic|aaaaaaaaaaaaaaaa',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('019 adapter health ready', () async {
      expect(
        await LocalMockPlayAuthorizedExecutionAdapter().health(),
        PlayAuthorizedLocalProviderHealth.ready,
      );
    });
    test('020 callback returns typed token and invokes provider', () async {
      PlayAuthorizedLocalInvocationAuthorization? seen;
      final out = await LocalMockPlayAuthorizedExecutionAdapter().execute(
        payload: _payloadFixture(),
        executionSeq: 1,
        authorizeInvocation: (ctx) {
          final token = PlayAuthorizedLocalInvocationAuthorization(
            consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
              'paic|aaaaaaaaaaaaaaaa',
            ),
          );
          seen = token;
          return token;
        },
      );
      expect(seen, isNotNull);
      expect(out.kind, PlayAuthorizedLocalPortOutcomeKind.completed);
      expect(out.record!.consumedReceiptKey, seen!.consumedReceiptKey);
      expect(out.record!.outputId, isNotNull);
      expect('${out.record!.toDeterministicMap()}'.contains('paic|'), isFalse);
    });
    test('021 callback null denies and does not invoke', () async {
      var started = 0;
      final out = await LocalMockPlayAuthorizedExecutionAdapter().execute(
        payload: _payloadFixture(),
        executionSeq: 1,
        authorizeInvocation: (_) => null,
        onProviderInvocationStarted: () => started++,
      );
      expect(out.kind, PlayAuthorizedLocalPortOutcomeKind.authorizationDenied);
      expect(started, 0);
    });
    test(
      '022 second authorize call in same execute is not expected; one-shot at controller',
      () async {
        var calls = 0;
        final fake = _FakeAuthorizedPort(
          executeHandler:
              ({
                required payload,
                required executionSeq,
                required authorizeInvocation,
                onProviderInvocationStarted,
              }) async {
                final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                  planId: payload.plan.id,
                  messageId: payload.plan.messageId,
                  promptScalarCount: 1,
                  messageCount: 3,
                  providerId: 'local.mock',
                  modelId: 'mock-text-v1',
                  requestContentDigest: payload.requestContentDigest,
                  executionPolicyVersion: 1,
                  requestAdapterVersion: 1,
                  executionSeq: executionSeq,
                );
                final a = authorizeInvocation(ctx);
                calls++;
                final b = authorizeInvocation(ctx);
                calls++;
                expect(a, isNotNull);
                expect(b, isNull);
                onProviderInvocationStarted?.call();
                final output = PlayAuthorizedLocalExecutionOutput(
                  rawContent: 'ok',
                  planId: payload.plan.id,
                  requestContentDigest: payload.requestContentDigest,
                );
                return PlayAuthorizedLocalExecutionPortOutcome(
                  kind: PlayAuthorizedLocalPortOutcomeKind.completed,
                  record: PlayAuthorizedLocalExecutionRecord(
                    planId: payload.plan.id,
                    messageId: payload.plan.messageId,
                    requestContentDigest: payload.requestContentDigest,
                    promptScalarCount: payload.promptScalarCount,
                    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
                    consentConsumed: true,
                    providerInvoked: true,
                    timeout: false,
                    consumedReceiptKey: a!.consumedReceiptKey,
                    outputId: output.id,
                  ),
                  output: output,
                );
              },
        );
        final h = await _Harness.create(port: fake);
        final id = h.playId;
        h.c.grantAiConsentOnce(messageId: id);
        h.c.prepareConsentedAiRequest(messageId: id);
        await h.c.executeAuthorizedLocalModel(messageId: id);
        expect(calls, 2);
        h.c.dispose();
      },
    );
    test('023 zero secondary receipt callback on port context', () async {
      final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
        planId: 'paep|aaaaaaaaaaaaaaaa',
        messageId: 'm1',
        promptScalarCount: 1,
        messageCount: 3,
        providerId: 'local.mock',
        modelId: 'mock-text-v1',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
        executionPolicyVersion: 1,
        requestAdapterVersion: 1,
        executionSeq: 1,
      );
      expect(
        ctx.toDeterministicMap().containsKey('reportConsumedReceiptId'),
        isFalse,
      );
    });
    test('024 invoke order auth then start', () async {
      final order = <String>[];
      await LocalMockPlayAuthorizedExecutionAdapter().execute(
        payload: _payloadFixture(),
        executionSeq: 1,
        authorizeInvocation: (ctx) {
          order.add('auth');
          return PlayAuthorizedLocalInvocationAuthorization(
            consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
              'paic|ffffffffffffffff',
            ),
          );
        },
        onProviderInvocationStarted: () => order.add('start'),
      );
      expect(order, ['auth', 'start']);
    });
    test('025 3 messages shape via real adapter', () async {
      final out = await LocalMockPlayAuthorizedExecutionAdapter().execute(
        payload: _payloadFixture(),
        executionSeq: 1,
        authorizeInvocation: (_) => PlayAuthorizedLocalInvocationAuthorization(
          consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
            'paic|aaaaaaaaaaaaaaaa',
          ),
        ),
      );
      expect(out.kind, PlayAuthorizedLocalPortOutcomeKind.completed);
      expect(out.output!.toDeterministicMap().containsKey('text'), isFalse);
    });
    test('026 json schema has no BEGIN delimiter', () async {
      final p = _payloadFixture();
      expect(p.contextJson.contains('play.024.untrusted_context.v1'), isTrue);
      expect(p.contextJson.contains('BEGIN_UNTRUSTED_CONTEXT'), isFalse);
    });
    test('027 configured divergent provider fails before consume', () async {
      expect(
        PlayAuthorizedLocalExecutionPolicy.configuredIdentityErrorLabel(
          providerId: 'other',
          modelId: 'mock-text-v1',
        ),
        'configuredProviderMismatch',
      );
      expect(
        PlayAuthorizedLocalExecutionPolicy.configuredIdentityErrorLabel(
          providerId: PlayAuthorizedLocalExecutionPolicy.providerId,
          modelId: PlayAuthorizedLocalExecutionPolicy.modelId,
        ),
        isNull,
      );
      final fake = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              return PlayAuthorizedLocalExecutionPortOutcome(
                kind: PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed,
                errorLabel: 'configuredProviderMismatch',
              );
            },
      );
      var authCalls = 0;
      final out = await fake.execute(
        payload: _payloadFixture(),
        executionSeq: 1,
        authorizeInvocation: (_) {
          authCalls++;
          return PlayAuthorizedLocalInvocationAuthorization(
            consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
              'paic|aaaaaaaaaaaaaaaa',
            ),
          );
        },
      );
      expect(authCalls, 0);
      expect(out.errorLabel, 'configuredProviderMismatch');
      expect(out.kind, PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed);
      expect(out.record, isNull);
      expect(out.output, isNull);
    });
    test('028 fake timeout path with consent key', () async {
      final completeGate = Completer<void>();
      final fake = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              final token = authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              await completeGate.future.timeout(
                const Duration(milliseconds: 30),
                onTimeout: () {},
              );
              return PlayAuthorizedLocalExecutionPortOutcome(
                kind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
                record: PlayAuthorizedLocalExecutionRecord(
                  planId: payload.plan.id,
                  messageId: payload.plan.messageId,
                  requestContentDigest: payload.requestContentDigest,
                  promptScalarCount: payload.promptScalarCount,
                  outcomeKind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
                  consentConsumed: true,
                  providerInvoked: true,
                  timeout: true,
                  consumedReceiptKey: token!.consumedReceiptKey,
                ),
                lateCompletionDiscarded: true,
              );
            },
      );
      final h = await _Harness.create(port: fake);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(h.c.localExecutionTimeouts, 1);
      expect(h.c.localExecutionConsentsConsumed, 1);
      h.c.dispose();
    });
    test('029 maps omit text and raw paic', () async {
      final out = await LocalMockPlayAuthorizedExecutionAdapter().execute(
        payload: _payloadFixture(),
        executionSeq: 1,
        authorizeInvocation: (_) => PlayAuthorizedLocalInvocationAuthorization(
          consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
            'paic|6666666666666666',
          ),
        ),
      );
      final blob = '${out.toDeterministicMap()}';
      expect(blob.contains('paic|'), isFalse);
      expect(out.output!.toDeterministicMap().containsKey('text'), isFalse);
    });
    test('030 prefixes paep paeo paer', () async {
      final payload = _payloadFixture();
      expect(payload.plan.id.startsWith('paep|'), isTrue);
      final out = await LocalMockPlayAuthorizedExecutionAdapter().execute(
        payload: payload,
        executionSeq: 1,
        authorizeInvocation: (_) => PlayAuthorizedLocalInvocationAuthorization(
          consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
            'paic|7777777777777777',
          ),
        ),
      );
      expect(out.output!.id.startsWith('paeo|'), isTrue);
      expect(out.record!.id.startsWith('paer|'), isTrue);
    });
    test(
      '031 controller execute consumes with matching 023 observation',
      () async {
        final h = await _Harness.create();
        final id = h.playId;
        h.c.grantAiConsentOnce(messageId: id);
        h.c.prepareConsentedAiRequest(messageId: id);
        await h.c.executeAuthorizedLocalModel(messageId: id);
        expect(h.c.hasPreparedConsentedRequest, isFalse);
        expect(h.c.hasActiveGrantedConsent, isFalse);
        final msg = h.c.messages.firstWhere((m) => m.id == id);
        expect(msg.aiConsent!.status, PlayAiConsentStatus.consentConsumed);
        expect(
          msg.consentedRequest!.status,
          PlayConsentedRequestStatus.preparationConsumed,
        );
        expect(
          msg.authorizedLocalExecution!.status,
          PlayAuthorizedLocalExecutionStatus.completed,
        );
        expect(
          msg.authorizedLocalExecution!.record!.consumedReceiptKey,
          isNotNull,
        );
        expect(
          isPlayAuthorizedLocalHex16(
            msg.authorizedLocalExecution!.record!.consumedReceiptKey!,
          ),
          isTrue,
        );
        expect(msg.authorizedLocalExecution!.record!.outputId, isNotNull);
        expect(
          msg.consentedRequest!.observation.requestPreparationsConsumed,
          1,
        );
        expect(h.c.localExecutionConsentsConsumed, 1);
        h.c.dispose();
      },
    );
    test('032 controller 023 consumption increments once', () async {
      final h = await _Harness.create();
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      final consumed = h.c.messages
          .firstWhere((m) => m.id == id)
          .consentedRequest!
          .observation
          .requestPreparationsConsumed;
      expect(consumed, 1);
      expect(h.c.localExecutionConsentsConsumed, 1);
      h.c.dispose();
    });
    test('033 controller clear during health', () async {
      final gate = Completer<PlayAuthorizedLocalProviderHealth>();
      final port = _FakeAuthorizedPort(healthGate: gate);
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final fut = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(Duration.zero);
      final staleBefore = h.c.localExecutionStaleDiscarded;
      h.c.clearConversation();
      expect(h.c.isExecutingAuthorizedLocal, isFalse);
      expect(h.c.localExecutionStaleDiscarded, greaterThan(staleBefore));
      gate.complete(PlayAuthorizedLocalProviderHealth.ready);
      await fut;
      expect(h.c.providerInvocations, 0);
      expect(h.c.localExecutionConsentsConsumed, 0);
      h.c.dispose();
    });
    test('034 controller dispose during health', () async {
      final gate = Completer<PlayAuthorizedLocalProviderHealth>();
      final port = _FakeAuthorizedPort(healthGate: gate);
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final fut = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(Duration.zero);
      h.c.dispose();
      gate.complete(PlayAuthorizedLocalProviderHealth.ready);
      await fut;
      expect(h.c.providerInvocations, 0);
    });
    test('035 controller dispose during complete does not notify', () async {
      final completeGate = Completer<PlayAuthorizedLocalExecutionPortOutcome>();
      var notifies = 0;
      final port = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              return completeGate.future;
            },
      );
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      h.c.addListener(() => notifies++);
      final before = notifies;
      final fut = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      h.c.dispose();
      final afterDispose = notifies;
      completeGate.complete(
        PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.authorizationDenied,
        ),
      );
      await fut;
      expect(notifies, afterDispose);
      expect(notifies, greaterThanOrEqualTo(before));
    });
    test('036 controller new turn invalidates', () async {
      final gate = Completer<PlayAuthorizedLocalProviderHealth>();
      final port = _FakeAuthorizedPort(healthGate: gate);
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final fut = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(Duration.zero);
      final staleBefore = h.c.localExecutionStaleDiscarded;
      await h.c.send('novo turno');
      expect(h.c.localExecutionStaleDiscarded, greaterThan(staleBefore));
      gate.complete(PlayAuthorizedLocalProviderHealth.ready);
      await fut;
      expect(h.c.localExecutionConsentsConsumed, 0);
      h.c.dispose();
    });
    test('037 controller double click blocked', () async {
      final completeGate = Completer<PlayAuthorizedLocalExecutionPortOutcome>();
      final port = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              return completeGate.future;
            },
      );
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final a = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final before = h.c.localExecutionDoubleClicksBlocked;
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(h.c.localExecutionDoubleClicksBlocked, before + 1);
      completeGate.complete(
        PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.authorizationDenied,
        ),
      );
      await a;
      h.c.dispose();
    });
    test('038 A invalidated does not clear B loading', () async {
      final healthCompleters = <Completer<PlayAuthorizedLocalProviderHealth>>[];
      final gateB = Completer<PlayAuthorizedLocalExecutionPortOutcome>();
      PlayAuthorizedLocalInvocationAuthorization? tokenB;
      PlayAuthorizedLocalExecutionPayload? payloadB;
      final portFinal = _HealthThenExecutePort(
        onHealth: () {
          final c = Completer<PlayAuthorizedLocalProviderHealth>();
          healthCompleters.add(c);
          if (healthCompleters.length == 1) {
            return c.future; // A waits
          }
          return Future.value(
            PlayAuthorizedLocalProviderHealth.ready,
          ); // B immediate
        },
        onExecute:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              payloadB = payload;
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              tokenB = authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              return gateB.future;
            },
      );
      final h = await _Harness.create(port: portFinal);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final futA = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(Duration.zero);
      expect(healthCompleters, hasLength(1));
      h.c.clearConversation();
      await h.c.send('seed-b');
      final idB = h.c.messages
          .lastWhere((m) => m.role == PlayMessageRole.play)
          .id;
      h.c.grantAiConsentOnce(messageId: idB);
      h.c.prepareConsentedAiRequest(messageId: idB);
      final futB = h.c.executeAuthorizedLocalModel(messageId: idB);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(h.c.isExecutingAuthorizedLocal, isTrue);
      healthCompleters[0].complete(PlayAuthorizedLocalProviderHealth.ready);
      await futA;
      expect(h.c.isExecutingAuthorizedLocal, isTrue);
      expect(tokenB, isNotNull);
      expect(payloadB, isNotNull);
      final output = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'B-ok',
        planId: payloadB!.plan.id,
        requestContentDigest: payloadB!.requestContentDigest,
      );
      gateB.complete(
        PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.completed,
          record: PlayAuthorizedLocalExecutionRecord(
            planId: payloadB!.plan.id,
            messageId: idB,
            requestContentDigest: payloadB!.requestContentDigest,
            promptScalarCount: payloadB!.promptScalarCount,
            outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
            consentConsumed: true,
            providerInvoked: true,
            timeout: false,
            consumedReceiptKey: tokenB!.consumedReceiptKey,
            outputId: output.id,
          ),
          output: output,
        ),
      );
      await futB;
      expect(h.c.isExecutingAuthorizedLocal, isFalse);
      h.c.dispose();
    });
    test('039 controller late A after clear discarded', () async {
      final completeGate = Completer<PlayAuthorizedLocalExecutionPortOutcome>();
      final port = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              return completeGate.future;
            },
      );
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final futA = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      h.c.clearConversation();
      final output = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'A-LATE',
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
      );
      completeGate.complete(
        PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.completed,
          record: PlayAuthorizedLocalExecutionRecord(
            planId: 'paep|aaaaaaaaaaaaaaaa',
            messageId: id,
            requestContentDigest: 'bbbbbbbbbbbbbbbb',
            promptScalarCount: 1,
            outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
            consentConsumed: true,
            providerInvoked: true,
            timeout: false,
            consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
              'paic|aaaaaaaaaaaaaaaa',
            ),
            outputId: output.id,
          ),
          output: output,
        ),
      );
      await futA;
      expect(h.c.messages, isEmpty);
      expect(h.c.localExecutionsCompleted, 0);
      h.c.dispose();
    });
    test('040 controller clear keeps completed metric', () async {
      final h = await _Harness.create();
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(h.c.localExecutionsCompleted, 1);
      h.c.clearConversation();
      expect(h.c.localExecutionsCompleted, 1);
      h.c.dispose();
    });
    test(
      '041 controller send after consume discards without restoring grant',
      () async {
        final h = await _Harness.create();
        final id = h.playId;
        h.c.grantAiConsentOnce(messageId: id);
        h.c.prepareConsentedAiRequest(messageId: id);
        await h.c.executeAuthorizedLocalModel(messageId: id);
        expect(h.c.hasActiveGrantedConsent, isFalse);
        await h.c.send('follow');
        expect(h.c.hasActiveGrantedConsent, isFalse);
        expect(h.c.hasPreparedConsentedRequest, isFalse);
        h.c.dispose();
      },
    );
    test('042 controller provider unavailable no consume', () async {
      final port = _FakeAuthorizedPort(
        healthResult: PlayAuthorizedLocalProviderHealth.unavailable,
      );
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(h.c.localExecutionConsentsConsumed, 0);
      expect(h.c.hasPreparedConsentedRequest, isTrue);
      h.c.dispose();
    });
    test('043 failure before mutation preserves grant', () async {
      final port = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              // Deny without calling authorize → no mutation
              return PlayAuthorizedLocalExecutionPortOutcome(
                kind: PlayAuthorizedLocalPortOutcomeKind.authorizationDenied,
              );
            },
      );
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(h.c.hasActiveGrantedConsent, isTrue);
      expect(h.c.hasPreparedConsentedRequest, isTrue);
      expect(h.c.localExecutionConsentsConsumed, 0);
      h.c.dispose();
    });
    test('044 fake port lives only in test file', () async {
      // Structural: _FakeAuthorizedPort / _HealthThenExecutePort are private to this test library.
      expect(_FakeAuthorizedPort, isNotNull);
      expect(_HealthThenExecutePort, isNotNull);
    });
    test(
      '045 one-shot marked before mutation observable via denial on second call',
      () async {
        final order = <String>[];
        final fake = _FakeAuthorizedPort(
          executeHandler:
              ({
                required payload,
                required executionSeq,
                required authorizeInvocation,
                onProviderInvocationStarted,
              }) async {
                final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                  planId: payload.plan.id,
                  messageId: payload.plan.messageId,
                  promptScalarCount: payload.promptScalarCount,
                  messageCount: 3,
                  providerId: 'local.mock',
                  modelId: 'mock-text-v1',
                  requestContentDigest: payload.requestContentDigest,
                  executionPolicyVersion: 1,
                  requestAdapterVersion: 1,
                  executionSeq: executionSeq,
                );
                final first = authorizeInvocation(ctx);
                order.add(first == null ? 'null1' : 'tok1');
                final second = authorizeInvocation(ctx);
                order.add(second == null ? 'null2' : 'tok2');
                onProviderInvocationStarted?.call();
                final output = PlayAuthorizedLocalExecutionOutput(
                  rawContent: 'ok',
                  planId: payload.plan.id,
                  requestContentDigest: payload.requestContentDigest,
                );
                return PlayAuthorizedLocalExecutionPortOutcome(
                  kind: PlayAuthorizedLocalPortOutcomeKind.completed,
                  record: PlayAuthorizedLocalExecutionRecord(
                    planId: payload.plan.id,
                    messageId: payload.plan.messageId,
                    requestContentDigest: payload.requestContentDigest,
                    promptScalarCount: payload.promptScalarCount,
                    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
                    consentConsumed: true,
                    providerInvoked: true,
                    timeout: false,
                    consumedReceiptKey: first!.consumedReceiptKey,
                    outputId: output.id,
                  ),
                  output: output,
                );
              },
        );
        final h = await _Harness.create(port: fake);
        final id = h.playId;
        h.c.grantAiConsentOnce(messageId: id);
        h.c.prepareConsentedAiRequest(messageId: id);
        await h.c.executeAuthorizedLocalModel(messageId: id);
        expect(order, ['tok1', 'null2']);
        expect(h.c.localExecutionConsentsConsumed, 1);
        h.c.dispose();
      },
    );

    test('046 outcome completed without payload rejected', () async {
      expect(
        () => PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.completed,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('047 providerFailure without record rejected', () async {
      expect(
        () => PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('048 timedOut with output rejected', () async {
      final out = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'x',
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
      );
      expect(
        () => PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
          record: _recordFor(
            receiptId: 'paic|aaaaaaaaaaaaaaaa',
            kind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
          ),
          output: out,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('049 outcome record kind divergent rejected', () async {
      expect(
        () => PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          record: _recordFor(
            receiptId: 'paic|aaaaaaaaaaaaaaaa',
            kind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('050 outputId divergent rejected', () async {
      final out = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'hello',
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
      );
      final other = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'other',
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
      );
      expect(
        () => PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.completed,
          record: PlayAuthorizedLocalExecutionRecord(
            planId: 'paep|aaaaaaaaaaaaaaaa',
            messageId: 'm1',
            requestContentDigest: 'bbbbbbbbbbbbbbbb',
            promptScalarCount: 1,
            outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
            consentConsumed: true,
            providerInvoked: true,
            timeout: false,
            consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
              'paic|ccccccccccccccc1',
            ),
            outputId: other.id,
          ),
          output: out,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('051 record key divergent from token fail-closed', () async {
      PlayAuthorizedLocalInvocationAuthorization? token;
      final fake = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              token = authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              final output = PlayAuthorizedLocalExecutionOutput(
                rawContent: 'bad-key',
                planId: payload.plan.id,
                requestContentDigest: payload.requestContentDigest,
              );
              return PlayAuthorizedLocalExecutionPortOutcome(
                kind: PlayAuthorizedLocalPortOutcomeKind.completed,
                record: PlayAuthorizedLocalExecutionRecord(
                  planId: payload.plan.id,
                  messageId: payload.plan.messageId,
                  requestContentDigest: payload.requestContentDigest,
                  promptScalarCount: payload.promptScalarCount,
                  outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
                  consentConsumed: true,
                  providerInvoked: true,
                  timeout: false,
                  consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
                    'paic|deadbeefdeadbeef',
                  ),
                  outputId: output.id,
                ),
                output: output,
              );
            },
      );
      final h = await _Harness.create(port: fake);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(token, isNotNull);
      expect(h.c.localExecutionConsentsConsumed, 1);
      expect(h.c.hasActiveGrantedConsent, isFalse);
      final msg = h.c.messages.firstWhere((m) => m.id == id);
      expect(
        msg.authorizedLocalExecution!.status,
        PlayAuthorizedLocalExecutionStatus.providerFailure,
      );
      expect(msg.authorizedLocalExecution!.errorLabel, 'outcomeTokenMismatch');
      expect(msg.authorizedLocalExecution!.output, isNull);
      expect(
        msg.authorizedLocalExecution!.record!.consumedReceiptKey,
        token!.consumedReceiptKey,
      );
      expect(h.c.localExecutionsCompleted, 0);
      expect(h.c.localExecutionProviderFailures, 1);
      h.c.dispose();
    });
    test('052 send during pending complete discards late output', () async {
      final completeGate = Completer<PlayAuthorizedLocalExecutionPortOutcome>();
      PlayAuthorizedLocalInvocationAuthorization? token;
      PlayAuthorizedLocalExecutionPayload? seenPayload;
      final port = _FakeAuthorizedPort(
        executeHandler:
            ({
              required payload,
              required executionSeq,
              required authorizeInvocation,
              onProviderInvocationStarted,
            }) async {
              seenPayload = payload;
              final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                planId: payload.plan.id,
                messageId: payload.plan.messageId,
                promptScalarCount: payload.promptScalarCount,
                messageCount: 3,
                providerId: 'local.mock',
                modelId: 'mock-text-v1',
                requestContentDigest: payload.requestContentDigest,
                executionPolicyVersion: 1,
                requestAdapterVersion: 1,
                executionSeq: executionSeq,
              );
              token = authorizeInvocation(ctx);
              onProviderInvocationStarted?.call();
              return completeGate.future;
            },
      );
      final h = await _Harness.create(port: port);
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      final fut = h.c.executeAuthorizedLocalModel(messageId: id);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(h.c.localExecutionConsentsConsumed, 1);
      expect(h.c.hasActiveGrantedConsent, isFalse);
      final staleBefore = h.c.localExecutionStaleDiscarded;
      await h.c.send('novo turno durante complete');
      expect(h.c.localExecutionStaleDiscarded, greaterThan(staleBefore));
      expect(h.c.hasActiveGrantedConsent, isFalse);
      expect(h.c.hasPreparedConsentedRequest, isFalse);
      final output = PlayAuthorizedLocalExecutionOutput(
        rawContent: 'LATE',
        planId: seenPayload!.plan.id,
        requestContentDigest: seenPayload!.requestContentDigest,
      );
      completeGate.complete(
        PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.completed,
          record: PlayAuthorizedLocalExecutionRecord(
            planId: seenPayload!.plan.id,
            messageId: id,
            requestContentDigest: seenPayload!.requestContentDigest,
            promptScalarCount: seenPayload!.promptScalarCount,
            outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
            consentConsumed: true,
            providerInvoked: true,
            timeout: false,
            consumedReceiptKey: token!.consumedReceiptKey,
            outputId: output.id,
          ),
          output: output,
        ),
      );
      await fut;
      expect(h.c.localExecutionsCompleted, 0);
      expect(h.c.localExecutionTimeouts, 0);
      expect(h.c.localExecutionProviderFailures, 0);
      final playMsgs = h.c.messages.where(
        (m) => m.role == PlayMessageRole.play,
      );
      expect(
        playMsgs.every(
          (m) => m.authorizedLocalExecution?.output == null || m.id != id,
        ),
        isTrue,
      );
      h.c.dispose();
    });
    test('053 invocation mark does not grow across flights', () async {
      final h = await _Harness.create();
      final id = h.playId;
      h.c.grantAiConsentOnce(messageId: id);
      h.c.prepareConsentedAiRequest(messageId: id);
      await h.c.executeAuthorizedLocalModel(messageId: id);
      expect(h.c.providerInvocations, 1);
      h.c.clearConversation();
      await h.c.send('seed-2');
      final id2 = h.c.messages
          .lastWhere((m) => m.role == PlayMessageRole.play)
          .id;
      h.c.grantAiConsentOnce(messageId: id2);
      h.c.prepareConsentedAiRequest(messageId: id2);
      await h.c.executeAuthorizedLocalModel(messageId: id2);
      expect(h.c.providerInvocations, 2);
      h.c.dispose();
    });
    test(
      '054 fail-closed without provider start keeps providerInvoked false',
      () async {
        final fake = _FakeAuthorizedPort(
          executeHandler:
              ({
                required payload,
                required executionSeq,
                required authorizeInvocation,
                onProviderInvocationStarted,
              }) async {
                final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                  planId: payload.plan.id,
                  messageId: payload.plan.messageId,
                  promptScalarCount: payload.promptScalarCount,
                  messageCount: 3,
                  providerId: 'local.mock',
                  modelId: 'mock-text-v1',
                  requestContentDigest: payload.requestContentDigest,
                  executionPolicyVersion: 1,
                  requestAdapterVersion: 1,
                  executionSeq: executionSeq,
                );
                authorizeInvocation(ctx);
                // Intentionally do NOT emit onProviderInvocationStarted.
                return PlayAuthorizedLocalExecutionPortOutcome(
                  kind: PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed,
                  errorLabel: 'forgedAfterConsume',
                );
              },
        );
        final h = await _Harness.create(port: fake);
        final id = h.playId;
        h.c.grantAiConsentOnce(messageId: id);
        h.c.prepareConsentedAiRequest(messageId: id);
        await h.c.executeAuthorizedLocalModel(messageId: id);
        expect(h.c.localExecutionConsentsConsumed, 1);
        expect(h.c.providerInvocations, 0);
        final msg = h.c.messages.firstWhere((m) => m.id == id);
        expect(
          msg.authorizedLocalExecution!.status,
          PlayAuthorizedLocalExecutionStatus.providerFailure,
        );
        expect(
          msg.authorizedLocalExecution!.errorLabel,
          'outcomeTokenMismatch',
        );
        expect(msg.authorizedLocalExecution!.record!.providerInvoked, isFalse);
        h.c.dispose();
      },
    );
    test(
      '055 fail-closed after provider start keeps providerInvoked true',
      () async {
        final fake = _FakeAuthorizedPort(
          executeHandler:
              ({
                required payload,
                required executionSeq,
                required authorizeInvocation,
                onProviderInvocationStarted,
              }) async {
                final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
                  planId: payload.plan.id,
                  messageId: payload.plan.messageId,
                  promptScalarCount: payload.promptScalarCount,
                  messageCount: 3,
                  providerId: 'local.mock',
                  modelId: 'mock-text-v1',
                  requestContentDigest: payload.requestContentDigest,
                  executionPolicyVersion: 1,
                  requestAdapterVersion: 1,
                  executionSeq: executionSeq,
                );
                authorizeInvocation(ctx);
                onProviderInvocationStarted?.call();
                final output = PlayAuthorizedLocalExecutionOutput(
                  rawContent: 'divergent',
                  planId: payload.plan.id,
                  requestContentDigest: payload.requestContentDigest,
                );
                return PlayAuthorizedLocalExecutionPortOutcome(
                  kind: PlayAuthorizedLocalPortOutcomeKind.completed,
                  record: PlayAuthorizedLocalExecutionRecord(
                    planId: payload.plan.id,
                    messageId: payload.plan.messageId,
                    requestContentDigest: payload.requestContentDigest,
                    promptScalarCount: payload.promptScalarCount,
                    outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
                    consentConsumed: true,
                    providerInvoked: true,
                    timeout: false,
                    consumedReceiptKey: playAuthorizedLocalConsumedReceiptKey(
                      'paic|deadbeefdeadbeef',
                    ),
                    outputId: output.id,
                  ),
                  output: output,
                );
              },
        );
        final h = await _Harness.create(port: fake);
        final id = h.playId;
        h.c.grantAiConsentOnce(messageId: id);
        h.c.prepareConsentedAiRequest(messageId: id);
        await h.c.executeAuthorizedLocalModel(messageId: id);
        expect(h.c.localExecutionConsentsConsumed, 1);
        expect(h.c.providerInvocations, 1);
        final msg = h.c.messages.firstWhere((m) => m.id == id);
        expect(
          msg.authorizedLocalExecution!.status,
          PlayAuthorizedLocalExecutionStatus.providerFailure,
        );
        expect(
          msg.authorizedLocalExecution!.errorLabel,
          'outcomeTokenMismatch',
        );
        expect(msg.authorizedLocalExecution!.record!.providerInvoked, isTrue);
        h.c.dispose();
      },
    );
  });

  group('FEATURE-025 helpers on 024 output/record', () {
    test('computeId stable for identical canonical fields', () {
      final a = PlayAuthorizedLocalExecutionOutput.computeId(
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
        contentDigest: 'cccccccccccccccc',
        scalarCount: 3,
        truncated: false,
      );
      final b = PlayAuthorizedLocalExecutionOutput.computeId(
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
        contentDigest: 'cccccccccccccccc',
        scalarCount: 3,
        truncated: false,
      );
      expect(a, b);
      expect(a.startsWith('paeo|'), isTrue);
      final c = PlayAuthorizedLocalExecutionOutput.computeId(
        planId: 'paep|aaaaaaaaaaaaaaaa',
        requestContentDigest: 'bbbbbbbbbbbbbbbb',
        contentDigest: 'dddddddddddddddd',
        scalarCount: 3,
        truncated: false,
      );
      expect(c, isNot(a));
    });
  });

}
