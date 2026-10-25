import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_tool_executor.dart';
import 'package:flutter_test/flutter_test.dart';

PlayGroundedContextPack _pack({
  required String messageId,
  required String correlationId,
  required String text,
  PlayGroundedContextEntryKind kind = PlayGroundedContextEntryKind.responseFact,
}) {
  final identity = playGroundedOpaqueSourceIdentity('022|src|$messageId|$text');
  final ref = PlayGroundedContextSourceRef(
    sourceKind: PlayGroundedContextSourceKind.response,
    associationKind: PlayGroundedContextAssociationKind.none,
    opaqueSourceIdentity: identity,
    opaqueEvidenceKeys: const [],
    consulted: false,
  );
  final entry = PlayGroundedContextEntry(
    kind: kind,
    support: PlayGroundedContextSupport.supported,
    text: text,
    truncated: false,
    opaqueSourceKeys: [ref.opaqueKey],
    opaqueEvidenceKeys: const [],
  );
  return PlayGroundedContextPack(
    playMessageId: messageId,
    correlationId: correlationId,
    integrityReportId:
        'ptir|${playGroundedContextStableDigest('022|ptir|$messageId')}',
    entries: [entry],
    sources: [PlayGroundedContextSource(ref: ref)],
    truncatedEntries: 0,
    truncatedByBudget: 0,
    materialSanitizations: 0,
    duplicatesCollapsed: 0,
    continuityRejected: 0,
    sourcesExcludedByBudget: 0,
  );
}

PlayGroundedContextPackResult _readyResult(PlayGroundedContextPack pack) {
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

/// Privacy-matrix fixture only (test/). Never eligible in catalog v1.
PlayAiConsentDestination _remoteDestination({
  PlayAiConsentRegion region = PlayAiConsentRegion.brazil,
  PlayAiConsentRetention retention = PlayAiConsentRetention.upTo30Days,
  PlayAiConsentTraining training = PlayAiConsentTraining.disabled,
}) => PlayAiConsentDestination(
  kind: PlayAiConsentDestinationKind.remoteProvider,
  providerIdentityKey: playAiConsentOpaqueKey('provider|remoteFixture'),
  modelIdentityKey: playAiConsentOpaqueKey('model|remoteFixture'),
  region: region,
  retention: retention,
  training: training,
  configRevision: PlayAiConsentConfigRevision.positiveInt(1),
);

PlayAiDisclosure _disclosure({
  String messageId = 'm1',
  String text = 'alpha fact disclosure',
  PlayAiConsentDestination? destination,
}) {
  final pack = _pack(messageId: messageId, correlationId: 'c1', text: text);
  final proj = const PlayAiConsentPackProjectionAdapter().project(
    _readyResult(pack),
    playMessageId: messageId,
    correlationId: 'c1',
  )!;
  return PlayAiDisclosure(
    projection: proj,
    destination: destination ?? PlayAiConsentDestination.localMock(),
  );
}

PlayAiConsentReceipt _receipt({required PlayAiConsentDecision decision}) {
  final d = _disclosure();
  return const LocalPlayAiConsentEngine().buildReceipt(
    messageId: 'm1',
    correlationId: 'c1',
    disclosure: d,
    consentGeneration: 1,
    decision: decision,
  );
}

PlayAiConsentResult _prepared({
  required String messageId,
  required PlayAiConsentStatus status,
  PlayAiDisclosure? disclosure,
}) {
  return PlayAiConsentResult(
    status: status,
    disclosure: disclosure,
    observation: const PlayAiConsentObservation(
      aiDisclosuresPrepared: 1,
      aiDisclosurePrerequisiteFailures: 0,
      aiDestinationRequired: 0,
      aiDestinationIneligible: 0,
      aiConsentFallbacks: 0,
      aiDisclosuresViewed: 0,
      aiConsentGranted: 0,
      aiConsentDenied: 0,
      aiConsentRevoked: 0,
      aiConsentInvalidated: 0,
    ),
  );
}

PlayAiConsentResult _preparedReady({
  required String messageId,
  required String text,
}) {
  final disclosure = _disclosure(messageId: messageId, text: text);
  return _prepared(
    messageId: messageId,
    status: PlayAiConsentStatus.disclosureReady,
    disclosure: disclosure,
  );
}

class _ConsentStubPipeline extends PlayLocalPipeline {
  _ConsentStubPipeline({
    required super.capabilities,
    required List<PlayAiConsentResult?> queue,
    super.clock,
  }) : _queue = List<PlayAiConsentResult?>.from(queue);

  final List<PlayAiConsentResult?> _queue;
  int _i = 0;

  void enqueue(PlayAiConsentResult? result) => _queue.add(result);

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final ai = _i < _queue.length
        ? _queue[_i++]
        : (_queue.isEmpty ? null : _queue.last);
    return PlayPipelineResult(
      replyText: 'Resposta PLAY',
      intentType: AssistantIntentType.unknown,
      toolId: 'none',
      correlationId: 'c-stub',
      aiConsent: ai,
    );
  }
}

class _ConsentHarness {
  _ConsentHarness._(this.controller, this.pipeline, this.observer);

  final PlayConversationController controller;
  final _ConsentStubPipeline pipeline;
  final CollectingPlayUiObserver observer;

  static Future<_ConsentHarness> ready({required String messageId}) {
    return withResult(
      messageId: messageId,
      result: _preparedReady(
        messageId: messageId,
        text: 'ready pack $messageId',
      ),
    );
  }

  static Future<_ConsentHarness> withResult({
    required String messageId,
    required PlayAiConsentResult result,
  }) async {
    final caps = AssistantCapabilities.localPlayUi();
    final observer = CollectingPlayUiObserver();
    final pipeline = _ConsentStubPipeline(
      capabilities: caps,
      queue: [result],
      clock: () => DateTime.utc(2026, 7, 25, 12),
    );
    final c = PlayConversationController(
      capabilities: caps,
      pipeline: pipeline,
      observer: observer,
      clock: () => DateTime.utc(2026, 7, 25, 12),
    );
    final h = _ConsentHarness._(c, pipeline, observer);
    await c.send('seed-$messageId');
    // Controller assigns its own playMessageId (p-N). Rewrite expectation
    // helpers to use last PLAY message id when messageId was a seed label.
    return h;
  }

  Future<void> pushPlayMessage({
    required String messageId,
    required PlayAiConsentResult? result,
  }) async {
    pipeline.enqueue(result);
    await controller.send('next-$messageId');
  }

  PlayMessageViewModel get lastPlay =>
      controller.messages.lastWhere((m) => m.role == PlayMessageRole.play);

  PlayMessageViewModel playAt(int indexFromEnd) {
    final plays = controller.messages
        .where((m) => m.role == PlayMessageRole.play)
        .toList();
    return plays[plays.length - 1 - indexFromEnd];
  }

  PlayMessageViewModel messageByPlayIndex(int zeroBased) {
    final plays = controller.messages
        .where((m) => m.role == PlayMessageRole.play)
        .toList();
    return plays[zeroBased];
  }

  PlayAiConsentViewModel uiFor(PlayMessageViewModel m) {
    final active =
        controller.hasActiveGrantedConsent &&
        controller.activeGrantedReceipt?.messageId == m.id;
    return PlayAiConsentViewModel.fromResult(
      m.aiConsent,
      enabled: true,
      isActiveGrantForMessage: active,
      isCurrentConsentContext: controller.isCurrentConsentContext(m.id),
    );
  }

  void grant(PlayMessageViewModel m) =>
      controller.grantAiConsentOnce(messageId: m.id);
  void deny(PlayMessageViewModel m) =>
      controller.denyAiConsent(messageId: m.id);
  void revoke(PlayMessageViewModel m) =>
      controller.revokeAiConsent(messageId: m.id);

  int get viewedCount =>
      observer.records.isEmpty ? 0 : observer.records.last.aiDisclosuresViewed;
}

void main() {
  group('FEATURE-022 PLAY AI Disclosure & Consent R2', () {
    test('1 policy immutable flags', () {
      expect(PlayAiConsentPolicy.policyVersion, 1);
      expect(PlayAiConsentPolicy.causesTransmission, isFalse);
      expect(PlayAiConsentPolicy.invokesProvider, isFalse);
      expect(PlayAiConsentPolicy.persistsConsent, isFalse);
      expect(PlayAiConsentPolicy.allowsGlobalAuthorization, isFalse);
      expect(PlayAiConsentPolicy.allowsRememberChoice, isFalse);
    });
    test('2 policy map flags', () {
      final m = PlayAiConsentPolicy.instance.toDeterministicMap();
      expect(m['causesTransmission'], false);
      expect(m['invokesProvider'], false);
    });
    test('3 caps default false', () {
      const c = AssistantCapabilities();
      expect(c.canPlayAiConsent, isFalse);
      expect(c.canPlayAiConsentDebug, isFalse);
    });
    test('4 localPlayAiConsent factory false', () {
      expect(
        AssistantCapabilities.localPlayAiConsent().canPlayAiConsent,
        isFalse,
      );
    });
    test('5 localPlayUi enables consent', () {
      expect(AssistantCapabilities.localPlayUi().canPlayAiConsent, isTrue);
    });
    test('6 debug only when demoFriendly', () {
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: true,
        ).canPlayAiConsentDebug,
        isTrue,
      );
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: false,
        ).canPlayAiConsentDebug,
        isFalse,
      );
    });
    test('7 digest hex16', () {
      expect(isPlayAiConsentHex16(playAiConsentStableDigest('x')), isTrue);
    });
    test('8 configRevision rejects zero and free string', () {
      expect(
        () => PlayAiConsentConfigRevision.positiveInt(0),
        throwsArgumentError,
      );
      expect(
        () => PlayAiConsentConfigRevision.opaqueHex16('abc'),
        throwsArgumentError,
      );
    });
    test('9 projection hides sentinel content', () {
      const sentinel = 'SENTINEL_CLIENT_ACME_BUDGET_999';
      final pack = _pack(messageId: 'm1', correlationId: 'c1', text: sentinel);
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      expect(proj.toDeterministicMap().toString().contains(sentinel), isFalse);
      expect(
        LocalPlayAiConsentEngine.projectionContainsNeedle(proj, sentinel),
        isFalse,
      );
    });
    test('10 adapter source omits .text and pack toDeterministicMap', () {
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/'
        'play_ai_consent_pack_projection_adapter.dart',
      ).readAsStringSync();
      expect(src.contains('.text'), isFalse);
      expect(src.contains('toDeterministicMap'), isFalse);
    });
    test('11 only adapter imports 021 domain', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_ai_disclosure_consent',
      );
      for (final f in dir.listSync().whereType<File>()) {
        final name = f.uri.pathSegments.last;
        final src = f.readAsStringSync();
        final imports021 = src.contains('play_grounded_context_pack/');
        if (name == 'play_ai_consent_pack_projection_adapter.dart') {
          expect(imports021, isTrue);
        } else if (name.endsWith('.dart') &&
            name != 'play_ai_disclosure_consent.dart') {
          expect(imports021, isFalse, reason: name);
        }
      }
    });
    test('12 engine/facade never take PackResult type in signatures', () {
      final eng = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/play_ai_consent_engine.dart',
      ).readAsStringSync();
      final fac = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/play_ai_consent_facade.dart',
      ).readAsStringSync();
      expect(eng.contains('PlayGroundedContextPackResult'), isFalse);
      expect(fac.contains('PlayGroundedContextPackResult'), isFalse);
    });
    test('13 projection rejects negative counters', () {
      expect(
        () => PlayAiConsentPackProjection(
          playMessageId: 'm1',
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          integrityReportKey: 'bbbbbbbbbbbbbbbb',
          projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
          policyVersion: 1,
          budgetVersion: 1,
          entryCount: -1,
          sourceCount: 0,
          totalScalars: 0,
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
          entryKindHistogram: const {},
          supportHistogram: const {},
          hasSources: false,
          hasTruncatedEntries: false,
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('14 projection rejects malformed packId', () {
      expect(
        () => PlayAiConsentPackProjection(
          playMessageId: 'm1',
          packId: 'bad',
          integrityReportKey: 'bbbbbbbbbbbbbbbb',
          projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
          policyVersion: 1,
          budgetVersion: 1,
          entryCount: 0,
          sourceCount: 0,
          totalScalars: 0,
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
          entryKindHistogram: const {},
          supportHistogram: const {},
          hasSources: false,
          hasTruncatedEntries: false,
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('15 projection rejects histogram mismatch', () {
      expect(
        () => PlayAiConsentPackProjection(
          playMessageId: 'm1',
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          integrityReportKey: 'bbbbbbbbbbbbbbbb',
          projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
          policyVersion: 1,
          budgetVersion: 1,
          entryCount: 2,
          sourceCount: 1,
          totalScalars: 2,
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
          entryKindHistogram: const {
            PlayAiConsentProjectedEntryKind.responseFact: 1,
          },
          supportHistogram: const {PlayAiConsentProjectedSupport.supported: 2},
          hasSources: true,
          hasTruncatedEntries: false,
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('16 projection maps are unmodifiable copies', () {
      final hist = <PlayAiConsentProjectedEntryKind, int>{
        PlayAiConsentProjectedEntryKind.responseFact: 1,
      };
      final support = <PlayAiConsentProjectedSupport, int>{
        PlayAiConsentProjectedSupport.supported: 1,
      };
      final proj = PlayAiConsentPackProjection(
        playMessageId: 'm1',
        packId: 'pgcp|aaaaaaaaaaaaaaaa',
        integrityReportKey: 'bbbbbbbbbbbbbbbb',
        projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entryCount: 1,
        sourceCount: 1,
        totalScalars: 1,
        truncatedEntries: 0,
        truncatedByBudget: 0,
        materialSanitizations: 0,
        duplicatesCollapsed: 0,
        continuityRejected: 0,
        sourcesExcludedByBudget: 0,
        entryKindHistogram: hist,
        supportHistogram: support,
        hasSources: true,
        hasTruncatedEntries: false,
        hasLimitations: false,
      );
      hist[PlayAiConsentProjectedEntryKind.responseFact] = 99;
      expect(
        proj.entryKindHistogram[PlayAiConsentProjectedEntryKind.responseFact],
        1,
      );
      expect(
        () =>
            proj.entryKindHistogram[PlayAiConsentProjectedEntryKind.decision] =
                1,
        throwsUnsupportedError,
      );
    });
    test('17 projection map has typed status not free packStatusName', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact one',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final m = proj.toDeterministicMap();
      expect(m.containsKey('packStatusName'), isFalse);
      expect(m['projectedPackStatus'], 'ready');
      expect(m.containsKey('playMessageId'), isFalse);
    });
    test('18 projection rejects outer whitespace messageId', () {
      expect(
        () => PlayAiConsentPackProjection(
          playMessageId: ' m1 ',
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          integrityReportKey: 'bbbbbbbbbbbbbbbb',
          projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
          policyVersion: 1,
          budgetVersion: 1,
          entryCount: 0,
          sourceCount: 0,
          totalScalars: 0,
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
          entryKindHistogram: const {},
          supportHistogram: const {},
          hasSources: false,
          hasTruncatedEntries: false,
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('19 capabilityDisabled', () {
      final r = LocalPlayAiConsentFacade(canPlayAiConsent: false)
          .prepareDisclosure(
            const PlayAiConsentPrepareInput(
              playMessageId: 'm',
              projection: null,
            ),
          );
      expect(r.status, PlayAiConsentStatus.capabilityDisabled);
    });
    test('20 null projection packUnavailable', () {
      final r = const LocalPlayAiConsentEngine().prepare(
        const PlayAiConsentPrepareInput(playMessageId: 'm', projection: null),
      );
      expect(r.status, PlayAiConsentStatus.packUnavailable);
    });
    test('21 messageId mismatch', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact two',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'OTHER',
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(r.status, PlayAiConsentStatus.prerequisitesUnavailable);
    });
    test('22 correlation bilateral conflict', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact three',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'cOTHER',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(r.status, PlayAiConsentStatus.prerequisitesUnavailable);
    });
    test('23 destinationRequired', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact four',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
        ),
      );
      expect(r.status, PlayAiConsentStatus.destinationRequired);
    });
    test('24 blocked pack unavailable', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact five',
      );
      final result = PlayGroundedContextPackResult(
        status: PlayGroundedContextPackStatus.integrityBlocked,
        pack: pack,
        observation: _readyResult(pack).observation,
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        result,
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      expect(
        proj.projectedPackStatus,
        PlayAiConsentProjectedPackStatus.unavailable,
      );
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(r.status, PlayAiConsentStatus.packUnavailable);
    });
    test('25 readyWithLimitations usable', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact six',
      );
      final result = PlayGroundedContextPackResult(
        status: PlayGroundedContextPackStatus.readyWithLimitations,
        pack: pack,
        observation: _readyResult(pack).observation,
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        result,
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(r.status, PlayAiConsentStatus.disclosureReady);
    });
    test('26 localMock eligible', () {
      final d = PlayAiConsentDestination.localMock();
      expect(d.isEligible, isTrue);
      expect(d.isExternal, isFalse);
      expect(d.id.startsWith('paid|'), isTrue);
    });
    test('27 onDevice eligible', () {
      expect(PlayAiConsentDestination.onDevice().isEligible, isTrue);
    });
    test('28 no remoteApproved factory in production API', () {
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/'
        'play_ai_consent_destination.dart',
      ).readAsStringSync();
      expect(src.contains('remoteApproved('), isFalse);
    });
    test('29 remote uncataloged fixture always ineligible', () {
      final d = _remoteDestination();
      expect(d.isEligible, isFalse);
      expect(d.providerKey, isNull);
      expect(d.modelKey, isNull);
      expect(d.processorKey, isNull);
      expect(d.kind, PlayAiConsentDestinationKind.remoteProvider);
    });
    test('30 remote training allowed ineligible', () {
      final d = _remoteDestination(training: PlayAiConsentTraining.allowed);
      expect(d.isEligible, isFalse);
    });
    test('31 remote training unknown ineligible', () {
      expect(
        _remoteDestination(training: PlayAiConsentTraining.unknown).isEligible,
        isFalse,
      );
    });
    test('32 remote retention unknown ineligible', () {
      expect(
        _remoteDestination(
          retention: PlayAiConsentRetention.unknown,
        ).isEligible,
        isFalse,
      );
    });
    test('33 remote unbounded retention ineligible', () {
      expect(
        _remoteDestination(
          retention: PlayAiConsentRetention.unboundedProviderPolicy,
        ).isEligible,
        isFalse,
      );
    });
    test('34 remote region unknown ineligible', () {
      expect(
        _remoteDestination(region: PlayAiConsentRegion.unknown).isEligible,
        isFalse,
      );
    });
    test('35 localMock rejects brazil region', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.localMock,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.brazil,
          retention: PlayAiConsentRetention.none,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('36 remote rejects localDevice region', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.remoteProvider,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.upTo30Days,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('37 revision change alters paid id', () {
      final a = PlayAiConsentDestination.localMock(
        configRevision: PlayAiConsentConfigRevision.positiveInt(1),
      );
      final b = PlayAiConsentDestination.localMock(
        configRevision: PlayAiConsentConfigRevision.positiveInt(2),
      );
      expect(a.id, isNot(b.id));
    });
    test('38 destination map omits identity keys and config tokens', () {
      final m = PlayAiConsentDestination.localMock().toDeterministicMap();
      expect(m.containsKey('providerIdentityKey'), isFalse);
      expect(m.containsKey('modelIdentityKey'), isFalse);
      expect(m.containsKey('configRevision'), isFalse);
      expect(m.containsKey('configRevisionToken'), isFalse);
      expect(m['hasConfigRevision'], true);
    });
    test('39 destination ineligible status from engine', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact seven',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
          destination: _remoteDestination(
            training: PlayAiConsentTraining.allowed,
          ),
        ),
      );
      expect(r.status, PlayAiConsentStatus.destinationIneligible);
    });
    test('40 disclosure id and concrete provider lines', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact eight',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final d = PlayAiDisclosure(
        projection: proj,
        destination: PlayAiConsentDestination.localMock(),
      );
      expect(d.id.startsWith('paim|'), isTrue);
      final lines = d.transparencyLinesPt.join('|');
      expect(lines.contains('Provedor: Mock local OPPER PRO'), isTrue);
      expect(lines.contains('Modelo: Modelo mock local v1'), isTrue);
      expect(lines.contains('Processador: Runtime local OPPER PRO'), isTrue);
      expect(lines.contains('identidades opacas'), isFalse);
      expect(lines.contains('Provedor remoto aprovado'), isFalse);
    });
    test('41 disclosure map omits raw messageId', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact nine',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final m = PlayAiDisclosure(
        projection: proj,
        destination: PlayAiConsentDestination.localMock(),
      ).toDeterministicMap();
      expect(m.containsKey('playMessageId'), isFalse);
      expect(m['hasPlayMessageId'], true);
    });
    test('42 disclosure deterministic retry', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact ten',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final dest = PlayAiConsentDestination.localMock();
      expect(
        PlayAiDisclosure(projection: proj, destination: dest).id,
        PlayAiDisclosure(projection: proj, destination: dest).id,
      );
    });
    test('43 receipt grantedOnce remainingUses 1 no timestamp', () {
      final r = _receipt(decision: PlayAiConsentDecision.grantedOnce);
      expect(r.remainingUses, 1);
      expect(r.id.startsWith('paic|'), isTrue);
      expect(r.toDeterministicMap().containsKey('timestamp'), isFalse);
      expect(r.toDeterministicMap().containsKey('messageId'), isFalse);
    });
    test('44 receipt denied remainingUses 0', () {
      expect(_receipt(decision: PlayAiConsentDecision.denied).remainingUses, 0);
    });
    test('45 receipt revoked remainingUses 0', () {
      expect(
        _receipt(decision: PlayAiConsentDecision.revoked).remainingUses,
        0,
      );
    });
    test('46 receipt invalidated remainingUses 0', () {
      expect(
        _receipt(decision: PlayAiConsentDecision.invalidated).remainingUses,
        0,
      );
    });
    test('47 receipt rejects malformed packId', () {
      expect(
        () => PlayAiConsentReceipt(
          messageId: 'm1',
          correlationId: 'c1',
          packId: 'pgcp|short',
          disclosureId: 'paim|aaaaaaaaaaaaaaaa',
          destinationId: 'paid|bbbbbbbbbbbbbbbb',
          budgetVersion: 1,
          consentGeneration: 0,
          decision: PlayAiConsentDecision.denied,
        ),
        throwsArgumentError,
      );
    });
    test('48 receipt rejects outer whitespace messageId', () {
      expect(
        () => PlayAiConsentReceipt(
          messageId: ' m1',
          correlationId: 'c1',
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          disclosureId: 'paim|bbbbbbbbbbbbbbbb',
          destinationId: 'paid|cccccccccccccccc',
          budgetVersion: 1,
          consentGeneration: 0,
          decision: PlayAiConsentDecision.denied,
        ),
        throwsArgumentError,
      );
    });
    test('49 receipt rejects negative generation', () {
      expect(
        () => PlayAiConsentReceipt(
          messageId: 'm1',
          correlationId: 'c1',
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          disclosureId: 'paim|bbbbbbbbbbbbbbbb',
          destinationId: 'paid|cccccccccccccccc',
          budgetVersion: 1,
          consentGeneration: -1,
          decision: PlayAiConsentDecision.denied,
        ),
        throwsArgumentError,
      );
    });
    test('50 PT labels for region retention training', () {
      expect(PlayAiConsentRegion.localDevice.labelPt, 'Dispositivo local');
      expect(PlayAiConsentRetention.upTo30Days.labelPt, 'Até 30 dias');
      expect(
        PlayAiConsentTraining.disabled.labelPt,
        'Treinamento desabilitado',
      );
    });
    test('51 prepare input has no consentGeneration field', () {
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/'
        'play_ai_consent_input.dart',
      ).readAsStringSync();
      expect(src.contains('consentGeneration'), isFalse);
    });
    test('52 pipeline prepareDisclosure exactly once', () {
      // CP-P6 — a cadeia FEATURE-015..022 (e portanto prepareDisclosure) foi
      // movida do pipeline para PlayTurnPostProcessor, preservando uma única
      // chamada por turno. A guarda acompanha o novo local e continua exigindo
      // que a chamada não se duplique nem reapareça no pipeline.
      final pipeline = File(
        'lib/features/assistant/presentation/play/play_local_pipeline.dart',
      ).readAsStringSync();
      final postProcessor = File(
        'lib/features/assistant/presentation/play/'
        'play_turn_post_processor.dart',
      ).readAsStringSync();
      expect('prepareDisclosure('.allMatches(pipeline).length, 0);
      expect('prepareDisclosure('.allMatches(postProcessor).length, 1);
      expect(pipeline.contains('consentGeneration: 0'), isFalse);
      expect(postProcessor.contains('consentGeneration: 0'), isFalse);
    });
    test('53 controller does not call prepareDisclosure', () {
      final src = File(
        'lib/features/assistant/presentation/play/play_conversation_controller.dart',
      ).readAsStringSync();
      expect(src.contains('prepareDisclosure'), isFalse);
    });
    test('54 active grant valid matrix generation mismatch', () {
      final disclosure = _disclosure();
      final r = const LocalPlayAiConsentEngine().buildReceipt(
        messageId: 'm1',
        correlationId: 'c1',
        disclosure: disclosure,
        consentGeneration: 3,
        decision: PlayAiConsentDecision.grantedOnce,
      );
      expect(
        const LocalPlayAiConsentEngine().isActiveGrantValid(
          receipt: r,
          currentGeneration: 4,
          currentMessageId: 'm1',
          currentPackId: disclosure.packId,
          currentDisclosureId: disclosure.id,
          currentDestinationId: disclosure.destinationId,
          currentBudgetVersion: disclosure.budgetVersion,
        ),
        isFalse,
      );
    });
    test('55 facade prepare metrics', () {
      final facade = LocalPlayAiConsentFacade(canPlayAiConsent: true);
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact metrics',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = facade.prepareDisclosure(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(r.status, PlayAiConsentStatus.disclosureReady);
      expect(r.observation.aiDisclosuresPrepared, 1);
    });
    test('56 facade destinationRequired metric', () {
      final facade = LocalPlayAiConsentFacade(canPlayAiConsent: true);
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact dest',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = facade.prepareDisclosure(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
        ),
      );
      expect(r.observation.aiDestinationRequired, 1);
    });
    test('57 result map hides secret content', () {
      final facade = LocalPlayAiConsentFacade(canPlayAiConsent: true);
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'SECRET_PAYLOAD_XYZ',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      );
      final r = facade.prepareDisclosure(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(
        r.toDeterministicMap().toString().contains('SECRET_PAYLOAD_XYZ'),
        isFalse,
      );
    });
    test('58 status label capabilityDisabled', () {
      expect(PlayAiConsentStatus.capabilityDisabled.labelPt, isNotEmpty);
    });
    test('59 status label prerequisitesUnavailable', () {
      expect(PlayAiConsentStatus.prerequisitesUnavailable.labelPt, isNotEmpty);
    });
    test('60 status label packUnavailable', () {
      expect(PlayAiConsentStatus.packUnavailable.labelPt, isNotEmpty);
    });
    test('61 status label destinationRequired', () {
      expect(PlayAiConsentStatus.destinationRequired.labelPt, isNotEmpty);
    });
    test('62 status label destinationIneligible', () {
      expect(PlayAiConsentStatus.destinationIneligible.labelPt, isNotEmpty);
    });
    test('63 status label disclosureReady', () {
      expect(PlayAiConsentStatus.disclosureReady.labelPt, isNotEmpty);
    });
    test('64 status label consentDenied', () {
      expect(PlayAiConsentStatus.consentDenied.labelPt, isNotEmpty);
    });
    test('65 status label consentGranted', () {
      expect(PlayAiConsentStatus.consentGranted.labelPt, isNotEmpty);
    });
    test('66 status label consentRevoked', () {
      expect(PlayAiConsentStatus.consentRevoked.labelPt, isNotEmpty);
    });
    test('67 status label consentInvalidated', () {
      expect(PlayAiConsentStatus.consentInvalidated.labelPt, isNotEmpty);
    });
    test('68 status label internalFallback', () {
      expect(PlayAiConsentStatus.internalFallback.labelPt, isNotEmpty);
    });
    test('69 decision denied', () {
      expect(PlayAiConsentDecision.denied.name, 'denied');
    });
    test('70 decision grantedOnce', () {
      expect(PlayAiConsentDecision.grantedOnce.name, 'grantedOnce');
    });
    test('71 decision revoked', () {
      expect(PlayAiConsentDecision.revoked.name, 'revoked');
    });
    test('72 decision invalidated', () {
      expect(PlayAiConsentDecision.invalidated.name, 'invalidated');
    });
    test('73 provider label localMockProvider', () {
      expect(PlayAiConsentProviderKey.localMockProvider.labelPt, isNotEmpty);
    });
    test('74 provider label onDeviceProvider', () {
      expect(PlayAiConsentProviderKey.onDeviceProvider.labelPt, isNotEmpty);
    });
    test('75 production catalog has no acme remote provider', () {
      final names = PlayAiConsentProviderKey.values.map((e) => e.name).toList();
      expect(names, isNot(contains('acmeRemoteProvider')));
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/'
        'play_ai_consent_types.dart',
      ).readAsStringSync();
      expect(src.contains('Acme AI Cloud'), isFalse);
      expect(src.contains('acmeRemote'), isFalse);
    });
    test('76 model label localMockModel', () {
      expect(PlayAiConsentModelKey.localMockModel.labelPt, isNotEmpty);
    });
    test('77 model label onDeviceModel', () {
      expect(PlayAiConsentModelKey.onDeviceModel.labelPt, isNotEmpty);
    });
    test('78 production catalog has no acme remote model', () {
      expect(
        PlayAiConsentModelKey.values.map((e) => e.name).toList(),
        isNot(contains('acmeRemoteChatModel')),
      );
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/'
        'play_ai_consent_types.dart',
      ).readAsStringSync();
      expect(src.contains('Acme Chat 4'), isFalse);
    });
    test('79 processor label localRuntime', () {
      expect(PlayAiConsentProcessorKey.localRuntime.labelPt, isNotEmpty);
    });
    test('80 processor label onDeviceRuntime', () {
      expect(PlayAiConsentProcessorKey.onDeviceRuntime.labelPt, isNotEmpty);
    });
    test('81 production catalog has no acme remote processor', () {
      expect(
        PlayAiConsentProcessorKey.values.map((e) => e.name).toList(),
        isNot(contains('acmeRemoteProcessor')),
      );
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/'
        'play_ai_consent_types.dart',
      ).readAsStringSync();
      expect(src.contains('Acme Inference Gateway'), isFalse);
    });
    test('82 catalog 225', () {
      expect(LocalMockToolExecutor.catalog, hasLength(225));
    });
    test('83 docs schema 12 catalog 225', () {
      final doc = File(
        'docs/assistant/play_ai_disclosure_consent.md',
      ).readAsStringSync();
      expect(doc.contains('225'), isTrue);
      expect(doc.contains('12'), isTrue);
    });
    test('84 architecture mentions 022', () {
      expect(
        File(
          'docs/assistant/architecture.md',
        ).readAsStringSync().contains('FEATURE-022'),
        isTrue,
      );
    });
    test('85 workflow mentions 022', () {
      expect(
        File(
          'docs/assistant/workflow.md',
        ).readAsStringSync().contains('FEATURE-022'),
        isTrue,
      );
    });
    test('86 assistant mentions 022', () {
      expect(
        File(
          'docs/assistant/assistant.md',
        ).readAsStringSync().contains('FEATURE-022'),
        isTrue,
      );
    });
    test('87 grounded pack mentions successor', () {
      expect(
        File(
          'docs/assistant/play_grounded_context_pack.md',
        ).readAsStringSync().contains('FEATURE-022'),
        isTrue,
      );
    });
    test('88 domain file count 14', () {
      final files = Directory(
        'lib/features/assistant/domain/play_ai_disclosure_consent',
      ).listSync().whereType<File>().where((f) => f.path.endsWith('.dart'));
      expect(files.length, 14);
    });
    test('89 no AssistantModelRequest in domain', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_ai_disclosure_consent',
      );
      for (final f in dir.listSync().whereType<File>()) {
        expect(f.readAsStringSync().contains('AssistantModelRequest'), isFalse);
      }
    });
    test('90 doc mentions generation only on controller', () {
      final doc = File(
        'docs/assistant/play_ai_disclosure_consent.md',
      ).readAsStringSync();
      expect(doc.contains('prepareDisclosure'), isTrue);
      expect(
        doc.toLowerCase().contains('geração') || doc.contains('geracao'),
        isTrue,
      );
    });
    test('91 facade has no receipt store', () {
      final src = File(
        'lib/features/assistant/domain/play_ai_disclosure_consent/play_ai_consent_facade.dart',
      ).readAsStringSync();
      expect(src.contains('PlayAiConsentReceipt'), isFalse);
    });
    test('92 limitation histogram', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'limit note here',
        kind: PlayGroundedContextEntryKind.limitation,
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      expect(proj.hasLimitations, isTrue);
    });
    test('93 remote region brazil eu us still ineligible without catalog', () {
      expect(
        _remoteDestination(region: PlayAiConsentRegion.brazil).isEligible,
        isFalse,
      );
      expect(
        _remoteDestination(
          region: PlayAiConsentRegion.europeanUnion,
        ).isEligible,
        isFalse,
      );
      expect(
        _remoteDestination(region: PlayAiConsentRegion.unitedStates).isEligible,
        isFalse,
      );
    });
    test('94 retention eligible three only', () {
      expect(PlayAiConsentRetention.none.isEligible, isTrue);
      expect(PlayAiConsentRetention.sessionOnly.isEligible, isTrue);
      expect(PlayAiConsentRetention.upTo30Days.isEligible, isTrue);
      expect(PlayAiConsentRetention.unknown.isEligible, isFalse);
    });
    test('95 observation flags', () {
      const o = PlayAiConsentObservation(
        aiDisclosuresPrepared: 0,
        aiDisclosurePrerequisiteFailures: 0,
        aiDestinationRequired: 0,
        aiDestinationIneligible: 0,
        aiConsentFallbacks: 0,
        aiDisclosuresViewed: 0,
        aiConsentGranted: 0,
        aiConsentDenied: 0,
        aiConsentRevoked: 0,
        aiConsentInvalidated: 0,
      );
      expect(o.toDeterministicMap()['causesTransmission'], false);
    });
    test('96 destinationCatalogVersion 1', () {
      expect(PlayAiConsentDestinationCatalog.version, 1);
    });
    test('97 onDevice rejects eu region', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.onDevice,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.onDeviceProvider,
          modelKey: PlayAiConsentModelKey.onDeviceModel,
          processorKey: PlayAiConsentProcessorKey.onDeviceRuntime,
          region: PlayAiConsentRegion.europeanUnion,
          retention: PlayAiConsentRetention.sessionOnly,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('98 provider key must be hex16', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.localMock,
          providerIdentityKey: 'nope',
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.none,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('99 transparency has no completion word', () {
      final lines = _disclosure().transparencyLinesPt.join(' ').toLowerCase();
      expect(lines.contains('completion'), isFalse);
    });
    test('100 empty projection packUnavailable', () {
      final proj = PlayAiConsentPackProjection(
        playMessageId: 'm1',
        packId: 'pgcp|aaaaaaaaaaaaaaaa',
        integrityReportKey: 'bbbbbbbbbbbbbbbb',
        projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entryCount: 0,
        sourceCount: 0,
        totalScalars: 0,
        truncatedEntries: 0,
        truncatedByBudget: 0,
        materialSanitizations: 0,
        duplicatesCollapsed: 0,
        continuityRejected: 0,
        sourcesExcludedByBudget: 0,
        entryKindHistogram: const {},
        supportHistogram: const {},
        hasSources: false,
        hasTruncatedEntries: false,
        hasLimitations: false,
        correlationId: 'c1',
      );
      final r = const LocalPlayAiConsentEngine().prepare(
        PlayAiConsentPrepareInput(
          playMessageId: 'm1',
          correlationId: 'c1',
          projection: proj,
          destination: PlayAiConsentDestination.localMock(),
        ),
      );
      expect(r.status, PlayAiConsentStatus.packUnavailable);
    });
    test('101 grant then deny is no-op leaving granted', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      expect(h.controller.hasActiveGrantedConsent, isTrue);
      h.deny(h.lastPlay);
      expect(h.controller.hasActiveGrantedConsent, isTrue);
      final cur = h.lastPlay;
      expect(cur.aiConsent!.status, PlayAiConsentStatus.consentGranted);
      expect(h.uiFor(cur).canDeny, isFalse);
      expect(h.uiFor(cur).canRevoke, isTrue);
    });
    test('102 grant then revoke valid', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      h.revoke(h.lastPlay);
      expect(h.controller.hasActiveGrantedConsent, isFalse);
      expect(h.lastPlay.aiConsent!.status, PlayAiConsentStatus.consentRevoked);
      expect(
        h.lastPlay.aiConsent!.receipt!.decision,
        PlayAiConsentDecision.revoked,
      );
    });
    test('103 revoke without grant is no-op', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final before = h.lastPlay.aiConsent!.status;
      h.revoke(h.lastPlay);
      expect(h.lastPlay.aiConsent!.status, before);
      expect(h.controller.hasActiveGrantedConsent, isFalse);
    });
    test('104 new context invalidates and updates prior message', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _prepared(
          messageId: 'm2',
          status: PlayAiConsentStatus.destinationRequired,
          disclosure: null,
        ),
      );
      final first = h.controller.messages.firstWhere((m) => m.id == firstId);
      expect(first.aiConsent!.status, PlayAiConsentStatus.consentInvalidated);
      expect(
        first.aiConsent!.receipt!.decision,
        PlayAiConsentDecision.invalidated,
      );
      expect(h.controller.hasActiveGrantedConsent, isFalse);
    });
    test('105 new grant invalidates previous grant', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _preparedReady(messageId: 'm2', text: 'second pack facts'),
      );
      h.grant(h.lastPlay);
      final first = h.controller.messages.firstWhere((m) => m.id == firstId);
      expect(first.aiConsent!.status, PlayAiConsentStatus.consentInvalidated);
      expect(h.controller.activeGrantedReceipt!.messageId, h.lastPlay.id);
      expect(h.controller.hasActiveGrantedConsent, isTrue);
    });
    test('106 historical message cannot grant', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _preparedReady(messageId: 'm2', text: 'newer pack facts'),
      );
      h.controller.grantAiConsentOnce(messageId: firstId);
      expect(h.controller.hasActiveGrantedConsent, isFalse);
      final first = h.controller.messages.firstWhere((m) => m.id == firstId);
      expect(first.aiConsent!.status, PlayAiConsentStatus.disclosureReady);
      expect(h.uiFor(first).canAuthorize, isFalse);
    });
    test('107 latest play without disclosure blocks old authorize', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _prepared(
          messageId: 'm2',
          status: PlayAiConsentStatus.packUnavailable,
          disclosure: null,
        ),
      );
      h.controller.grantAiConsentOnce(messageId: firstId);
      expect(h.controller.hasActiveGrantedConsent, isFalse);
      expect(
        h
            .uiFor(h.controller.messages.firstWhere((m) => m.id == firstId))
            .canAuthorize,
        isFalse,
      );
    });
    test('108 only one active grant', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _preparedReady(messageId: 'm2', text: 'another pack'),
      );
      h.grant(h.lastPlay);
      expect(h.controller.activeGrantedReceipt!.messageId, h.lastPlay.id);
      expect(
        h.controller.messages
            .firstWhere((m) => m.id == firstId)
            .aiConsent!
            .receipt!
            .decision,
        PlayAiConsentDecision.invalidated,
      );
    });
    test(
      '109 hasActiveGrantedConsent fail-closed on stale generation',
      () async {
        final h = await _ConsentHarness.ready(messageId: 'm1');
        h.grant(h.lastPlay);
        h.controller.clearConversation();
        expect(h.controller.hasActiveGrantedConsent, isFalse);
      },
    );
    test('110 clearConversation invalidates before wipe', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      final gen = h.controller.consentGeneration;
      h.controller.clearConversation();
      expect(h.controller.consentGeneration, gen + 1);
      expect(h.controller.hasActiveGrantedConsent, isFalse);
      expect(h.controller.messages, isEmpty);
    });
    test('111 dispose invalidates', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      h.controller.dispose();
      expect(h.controller.hasActiveGrantedConsent, isFalse);
    });
    test('112 viewed mismatch disclosureId does not increment', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final before = h.viewedCount;
      h.controller.markAiDisclosureViewed(
        messageId: h.lastPlay.id,
        disclosureId: 'paim|ffffffffffffffff',
      );
      expect(h.viewedCount, before);
    });
    test('113 viewed matching increments once via public observer', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final id = h.lastPlay.aiConsent!.disclosure!.id;
      final before = h.viewedCount;
      h.controller.markAiDisclosureViewed(
        messageId: h.lastPlay.id,
        disclosureId: id,
      );
      h.controller.markAiDisclosureViewed(
        messageId: h.lastPlay.id,
        disclosureId: id,
      );
      expect(h.viewedCount, before + 1);
    });
    test('114 deny then reauthorize', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.deny(h.lastPlay);
      expect(h.lastPlay.aiConsent!.status, PlayAiConsentStatus.consentDenied);
      expect(h.uiFor(h.lastPlay).canAuthorize, isTrue);
      h.grant(h.lastPlay);
      expect(h.controller.hasActiveGrantedConsent, isTrue);
      expect(h.lastPlay.aiConsent!.status, PlayAiConsentStatus.consentGranted);
    });
    test('115 deny on historical message no-op', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _preparedReady(messageId: 'm2', text: 'newer facts here'),
      );
      h.controller.denyAiConsent(messageId: firstId);
      expect(
        h.controller.messages
            .firstWhere((m) => m.id == firstId)
            .aiConsent!
            .status,
        PlayAiConsentStatus.disclosureReady,
      );
    });
    test('116 ui after grant shows revoke not deny', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      final ui = h.uiFor(h.lastPlay);
      expect(ui.canDeny, isFalse);
      expect(ui.canRevoke, isTrue);
      expect(ui.canAuthorize, isFalse);
    });
    test('117 ui provider model processor PT labels', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final ui = h.uiFor(h.lastPlay);
      expect(ui.providerLabel, 'Mock local OPPER PRO');
      expect(ui.modelLabel, 'Modelo mock local v1');
      expect(ui.processorLabel, 'Runtime local OPPER PRO');
      expect(ui.regionLabel, 'Dispositivo local');
    });
    test('118 revoke then reauthorize', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      h.revoke(h.lastPlay);
      expect(h.uiFor(h.lastPlay).canAuthorize, isTrue);
      h.grant(h.lastPlay);
      expect(h.controller.hasActiveGrantedConsent, isTrue);
    });
    test('119 destinationRequired ui block reason', () async {
      final h = await _ConsentHarness.withResult(
        messageId: 'm1',
        result: _prepared(
          messageId: 'm1',
          status: PlayAiConsentStatus.destinationRequired,
          disclosure: null,
        ),
      );
      expect(h.uiFor(h.lastPlay).canAuthorize, isFalse);
      expect(h.uiFor(h.lastPlay).blockReason, isNotNull);
    });
    test('120 remote otherApproved ineligible', () {
      expect(
        _remoteDestination(
          region: PlayAiConsentRegion.otherApproved,
        ).isEligible,
        isFalse,
      );
    });
    test('121 localMock training allowed throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.localMock,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.none,
          training: PlayAiConsentTraining.allowed,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('122 receipt rejects bad disclosure prefix', () {
      expect(
        () => PlayAiConsentReceipt(
          messageId: 'm1',
          correlationId: null,
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          disclosureId: 'paid|bbbbbbbbbbbbbbbb',
          destinationId: 'paid|cccccccccccccccc',
          budgetVersion: 1,
          consentGeneration: 0,
          decision: PlayAiConsentDecision.denied,
        ),
        throwsArgumentError,
      );
    });
    test('123 receipt rejects budgetVersion zero', () {
      expect(
        () => PlayAiConsentReceipt(
          messageId: 'm1',
          correlationId: null,
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          disclosureId: 'paim|bbbbbbbbbbbbbbbb',
          destinationId: 'paid|cccccccccccccccc',
          budgetVersion: 0,
          consentGeneration: 0,
          decision: PlayAiConsentDecision.denied,
        ),
        throwsArgumentError,
      );
    });
    test('124 stable digest file exists', () {
      expect(
        File(
          'lib/features/assistant/domain/play_ai_disclosure_consent/'
          'play_ai_consent_stable_digest.dart',
        ).existsSync(),
        isTrue,
      );
    });
    test('125 no status.dart file', () {
      expect(
        File(
          'lib/features/assistant/domain/play_ai_disclosure_consent/'
          'play_ai_consent_status.dart',
        ).existsSync(),
        isFalse,
      );
    });
    test('126 grant invalid when pack id differs', () {
      final disclosure = _disclosure();
      final r = const LocalPlayAiConsentEngine().buildReceipt(
        messageId: 'm1',
        correlationId: 'c1',
        disclosure: disclosure,
        consentGeneration: 1,
        decision: PlayAiConsentDecision.grantedOnce,
      );
      expect(
        const LocalPlayAiConsentEngine().isActiveGrantValid(
          receipt: r,
          currentGeneration: 1,
          currentMessageId: 'm1',
          currentPackId: 'pgcp|ffffffffffffffff',
          currentDisclosureId: disclosure.id,
          currentDestinationId: disclosure.destinationId,
          currentBudgetVersion: disclosure.budgetVersion,
        ),
        isFalse,
      );
    });
    test('127 viewed non-play message ignored', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      final before = h.viewedCount;
      h.controller.markAiDisclosureViewed(
        messageId: 'missing',
        disclosureId: h.lastPlay.aiConsent!.disclosure!.id,
      );
      expect(h.viewedCount, before);
    });
    test('128 maps omit displayNameLabelPt', () {
      final m = PlayAiConsentDestination.localMock().toDeterministicMap();
      expect(m.containsKey('displayNameLabelPt'), isFalse);
      expect(m.containsKey('processorLabelPt'), isFalse);
    });
    test('129 cross localMock with onDevice provider throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.localMock,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.onDeviceProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.none,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('130 cross localMock with onDevice model throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.localMock,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.onDeviceModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.none,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('131 cross localMock with onDevice processor throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.localMock,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.onDeviceRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.none,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('132 cross onDevice with localMock provider throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.onDevice,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.onDeviceModel,
          processorKey: PlayAiConsentProcessorKey.onDeviceRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.sessionOnly,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('133 cross onDevice with localMock model throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.onDevice,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.onDeviceProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.onDeviceRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.sessionOnly,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('134 cross onDevice with localRuntime processor throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.onDevice,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.onDeviceProvider,
          modelKey: PlayAiConsentModelKey.onDeviceModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.localDevice,
          retention: PlayAiConsentRetention.sessionOnly,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('135 remote binding catalog keys throws', () {
      expect(
        () => PlayAiConsentDestination(
          kind: PlayAiConsentDestinationKind.remoteProvider,
          providerIdentityKey: playAiConsentOpaqueKey('p'),
          modelIdentityKey: playAiConsentOpaqueKey('m'),
          providerKey: PlayAiConsentProviderKey.localMockProvider,
          modelKey: PlayAiConsentModelKey.localMockModel,
          processorKey: PlayAiConsentProcessorKey.localRuntime,
          region: PlayAiConsentRegion.brazil,
          retention: PlayAiConsentRetention.upTo30Days,
          training: PlayAiConsentTraining.disabled,
          configRevision: PlayAiConsentConfigRevision.positiveInt(1),
        ),
        throwsArgumentError,
      );
    });
    test('136 invalidated historical never reauthorizes', () async {
      final h = await _ConsentHarness.ready(messageId: 'm1');
      h.grant(h.lastPlay);
      final firstId = h.lastPlay.id;
      await h.pushPlayMessage(
        messageId: 'm2',
        result: _preparedReady(messageId: 'm2', text: 'next pack'),
      );
      final first = h.controller.messages.firstWhere((m) => m.id == firstId);
      expect(first.aiConsent!.status, PlayAiConsentStatus.consentInvalidated);
      expect(h.uiFor(first).canAuthorize, isFalse);
      h.controller.grantAiConsentOnce(messageId: firstId);
      expect(h.controller.activeGrantedReceipt?.messageId, isNot(firstId));
    });
    test('137 no public debugInject on controller', () {
      final src = File(
        'lib/features/assistant/presentation/play/'
        'play_conversation_controller.dart',
      ).readAsStringSync();
      expect(src.contains('debugInjectPlayAiConsentMessage'), isFalse);
      expect(src.contains('aiDisclosuresViewedForTest'), isFalse);
    });
    test('138 histogram rejects hasSources mismatch', () {
      expect(
        () => PlayAiConsentPackProjection(
          playMessageId: 'm1',
          packId: 'pgcp|aaaaaaaaaaaaaaaa',
          integrityReportKey: 'bbbbbbbbbbbbbbbb',
          projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
          policyVersion: 1,
          budgetVersion: 1,
          entryCount: 1,
          sourceCount: 0,
          totalScalars: 1,
          truncatedEntries: 0,
          truncatedByBudget: 0,
          materialSanitizations: 0,
          duplicatesCollapsed: 0,
          continuityRejected: 0,
          sourcesExcludedByBudget: 0,
          entryKindHistogram: const {
            PlayAiConsentProjectedEntryKind.responseFact: 1,
          },
          supportHistogram: const {PlayAiConsentProjectedSupport.supported: 1},
          hasSources: true,
          hasTruncatedEntries: false,
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('139 histogram map uses enum names only', () {
      final pack = _pack(
        messageId: 'm1',
        correlationId: 'c1',
        text: 'alpha fact one',
      );
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final hist = proj.toDeterministicMap()['entryKindHistogram'] as Map;
      expect(hist.keys, everyElement(isA<String>()));
      expect(hist.containsKey('responseFact'), isTrue);
    });
    test(
      '140 projection rejects false hasLimitations with limitation entries',
      () {
        expect(
          () => PlayAiConsentPackProjection(
            playMessageId: 'm1',
            packId: 'pgcp|aaaaaaaaaaaaaaaa',
            integrityReportKey: 'bbbbbbbbbbbbbbbb',
            projectedPackStatus: PlayAiConsentProjectedPackStatus.ready,
            policyVersion: 1,
            budgetVersion: 1,
            entryCount: 1,
            sourceCount: 1,
            totalScalars: 1,
            truncatedEntries: 0,
            truncatedByBudget: 0,
            materialSanitizations: 0,
            duplicatesCollapsed: 0,
            continuityRejected: 0,
            sourcesExcludedByBudget: 0,
            entryKindHistogram: const {
              PlayAiConsentProjectedEntryKind.limitation: 1,
            },
            supportHistogram: const {
              PlayAiConsentProjectedSupport.supported: 1,
            },
            hasSources: true,
            hasTruncatedEntries: false,
            hasLimitations: false,
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('FEATURE-024 consentConsumed extensions', () {
    test('024-01 consentConsumed label', () {
      expect(
        PlayAiConsentStatus.consentConsumed.labelPt,
        'Autorização utilizada',
      );
    });
    test('024-02 consumed decision remainingUses 0', () {
      final pack = _pack(messageId: 'm1', correlationId: 'c1', text: 'alpha');
      final proj = const PlayAiConsentPackProjectionAdapter().project(
        _readyResult(pack),
        playMessageId: 'm1',
        correlationId: 'c1',
      )!;
      final disclosure = PlayAiDisclosure(
        projection: proj,
        destination: PlayAiConsentDestination.localMock(),
      );
      final r = const LocalPlayAiConsentEngine().buildReceipt(
        messageId: 'm1',
        correlationId: 'c1',
        disclosure: disclosure,
        consentGeneration: 2,
        decision: PlayAiConsentDecision.consumed,
      );
      expect(r.remainingUses, 0);
      expect(r.isGrantedActive, isFalse);
    });
  });
}
