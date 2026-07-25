import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_consented_request_envelope/play_consented_request_envelope.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_tool_executor.dart';
import 'package:flutter_test/flutter_test.dart';

PlayGroundedContextPack _gpack(
  String messageId, {
  String text = 'alpha fact envelope',
  PlayGroundedContextEntryKind kind = PlayGroundedContextEntryKind.responseFact,
}) {
  final identity = playGroundedOpaqueSourceIdentity('023|$messageId|$text');
  final ref = PlayGroundedContextSourceRef(
    sourceKind: PlayGroundedContextSourceKind.response,
    associationKind: PlayGroundedContextAssociationKind.none,
    opaqueSourceIdentity: identity,
    opaqueEvidenceKeys: const [],
    consulted: false,
  );
  return PlayGroundedContextPack(
    playMessageId: messageId,
    correlationId: 'c1',
    integrityReportId:
        'ptir|${playGroundedContextStableDigest('023|ptir|$messageId')}',
    entries: [
      PlayGroundedContextEntry(
        kind: kind,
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
}

PlayGroundedContextPackResult _gready(
  String messageId, {
  String text = 'alpha fact envelope',
  PlayGroundedContextPackStatus status = PlayGroundedContextPackStatus.ready,
  PlayGroundedContextEntryKind kind = PlayGroundedContextEntryKind.responseFact,
}) {
  return PlayGroundedContextPackResult(
    status: status,
    pack: _gpack(messageId, text: text, kind: kind),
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

PlayConsentedRequestPackProjection _pproj(
  String messageId, {
  String text = 'alpha fact envelope',
}) => const PlayConsentedRequestPackProjectionAdapter().project(
  _gready(messageId, text: text),
  playMessageId: messageId,
  correlationId: 'c1',
)!;

PlayAiDisclosure _disc(
  String messageId, {
  String text = 'alpha fact envelope',
}) {
  final p = const PlayAiConsentPackProjectionAdapter().project(
    _gready(messageId, text: text),
    playMessageId: messageId,
    correlationId: 'c1',
  )!;
  return PlayAiDisclosure(
    projection: p,
    destination: PlayAiConsentDestination.localMock(),
  );
}

PlayConsentedRequestConsentProjection _cproj(
  String messageId, {
  PlayAiConsentDecision decision = PlayAiConsentDecision.grantedOnce,
  int gen = 1,
  PlayAiConsentDestinationKind kind = PlayAiConsentDestinationKind.localMock,
}) {
  final d = _disc(messageId);
  final receipt = const LocalPlayAiConsentEngine().buildReceipt(
    messageId: messageId,
    correlationId: 'c1',
    disclosure: d,
    consentGeneration: gen,
    decision: decision,
  );
  return const PlayConsentedRequestConsentProjectionAdapter().project(
    receipt: receipt,
    destinationKind: kind,
    correlationId: 'c1',
  )!;
}

PlayConsentedRequestResult prep(
  String messageId, {
  bool enabled = true,
  PlayConsentedRequestPackProjection? pack,
  PlayConsentedRequestConsentProjection? consent,
  PlayAiAuthorizationLease? lease,
  PlayConsentedRequestEnvelope? envelope,
  int gen = 1,
  String? corr = 'c1',
}) {
  return LocalPlayConsentedRequestFacade(
    canPlayConsentedRequestEnvelope: enabled,
  ).prepare(
    PlayConsentedRequestInput(
      playMessageId: messageId,
      activeConsentGeneration: gen,
      packProjection: pack ?? _pproj(messageId),
      consentProjection: consent ?? _cproj(messageId, gen: gen),
      existingLease: lease,
      existingEnvelope: envelope,
      correlationId: corr,
    ),
  );
}

class _Pipe extends PlayLocalPipeline {
  _Pipe({required super.capabilities});
  final String text = 'alpha fact envelope';
  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final id = playMessageId ?? 'p-1';
    final pack = _gready(id, text: text);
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
      replyText: 'ok',
      intentType: AssistantIntentType.unknown,
      toolId: 'none',
      correlationId: 'c1',
      groundedContextPack: pack,
      aiConsent: ai,
    );
  }
}

class _ThrowingEngine extends LocalPlayConsentedRequestEngine {
  const _ThrowingEngine();
  @override
  PlayConsentedRequestEnginePrepare prepare(PlayConsentedRequestInput input) {
    throw StateError('forced engine failure');
  }
}

class _ThrowingPackAdapter extends PlayConsentedRequestPackProjectionAdapter {
  const _ThrowingPackAdapter();
  @override
  PlayConsentedRequestPackProjection? project(
    PlayGroundedContextPackResult result, {
    required String playMessageId,
    String? correlationId,
  }) {
    throw StateError('forced pack adapter failure');
  }
}

/// Throws only on the first [project] call; subsequent calls succeed.
class _FlakyOncePackAdapter extends PlayConsentedRequestPackProjectionAdapter {
  int calls = 0;

  @override
  PlayConsentedRequestPackProjection? project(
    PlayGroundedContextPackResult result, {
    required String playMessageId,
    String? correlationId,
  }) {
    calls++;
    if (calls == 1) {
      throw StateError('transient pack adapter failure');
    }
    return const PlayConsentedRequestPackProjectionAdapter().project(
      result,
      playMessageId: playMessageId,
      correlationId: correlationId,
    );
  }
}

void main() {
  group('FEATURE-023 domain', () {
    test('1 prepared happy path', () {
      expect(prep('m1').status, PlayConsentedRequestStatus.prepared);
    });
    test('2 has lease and envelope', () {
      final r = prep('m1');
      expect(r.lease, isNotNull);
      expect(r.envelope, isNotNull);
    });
    test('3 prefixes', () {
      final r = prep('m1');
      expect(r.lease!.id.startsWith('pcrl|'), isTrue);
      expect(r.envelope!.id.startsWith('pcre|'), isTrue);
      expect(r.envelope!.segments.first.id.startsWith('pcrs|'), isTrue);
    });
    test('4 capability off', () {
      expect(
        prep('m1', enabled: false).status,
        PlayConsentedRequestStatus.capabilityDisabled,
      );
    });
    test('5 pack null', () {
      expect(
        LocalPlayConsentedRequestFacade(canPlayConsentedRequestEnvelope: true)
            .prepare(
              PlayConsentedRequestInput(
                playMessageId: 'm1',
                activeConsentGeneration: 1,
                consentProjection: _cproj('m1'),
              ),
            )
            .status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('6 consent null', () {
      expect(
        LocalPlayConsentedRequestFacade(canPlayConsentedRequestEnvelope: true)
            .prepare(
              PlayConsentedRequestInput(
                playMessageId: 'm1',
                activeConsentGeneration: 1,
                packProjection: _pproj('m1'),
              ),
            )
            .status,
        PlayConsentedRequestStatus.consentRequired,
      );
    });
    test('7 denied', () {
      expect(
        prep(
          'm1',
          consent: _cproj('m1', decision: PlayAiConsentDecision.denied),
        ).status,
        PlayConsentedRequestStatus.consentRequired,
      );
    });
    test('8 revoked', () {
      expect(
        prep(
          'm1',
          consent: _cproj('m1', decision: PlayAiConsentDecision.revoked),
        ).status,
        PlayConsentedRequestStatus.consentRequired,
      );
    });
    test('9 invalidated decision', () {
      expect(
        prep(
          'm1',
          consent: _cproj('m1', decision: PlayAiConsentDecision.invalidated),
        ).status,
        PlayConsentedRequestStatus.consentRequired,
      );
    });
    test('10 generation mismatch', () {
      expect(
        prep('m1', consent: _cproj('m1', gen: 2), gen: 1).status,
        PlayConsentedRequestStatus.consentRequired,
      );
    });
    test('11 message mismatch', () {
      expect(
        prep('m1', consent: _cproj('m2'), pack: _pproj('m2')).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('12 remote ineligible', () {
      expect(
        prep(
          'm1',
          consent: _cproj(
            'm1',
            kind: PlayAiConsentDestinationKind.remoteProvider,
          ),
        ).status,
        PlayConsentedRequestStatus.destinationIneligible,
      );
    });
    test('13 empty pack', () {
      final e = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: 'pgcp|aaaaaaaaaaaaaaaa',
        integrityReportKey: 'bbbbbbbbbbbbbbbb',
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entries: const [],
      );
      expect(
        prep('m1', pack: e).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('14 trusted first', () {
      expect(
        prep('m1').envelope!.segments.first.segmentKind,
        PlayConsentedRequestSegmentKind.trustedInstruction,
      );
    });
    test('15 instruction scalars in total', () {
      final e = prep('m1').envelope!;
      expect(
        e.totalScalarCount,
        e.instructionScalarCount + e.contextScalarCount,
      );
      expect(e.instructionScalarCount, greaterThan(0));
    });
    test('16 flags false', () {
      final m = PlayConsentedRequestPolicy.instance.toDeterministicMap();
      expect(m['causesTransmission'], false);
      expect(m['invokesProvider'], false);
      expect(m['consumesConsent'], false);
      expect(m['persistsEnvelope'], false);
    });
    test('17 versions 1', () {
      expect(PlayConsentedRequestPolicy.requestPolicyVersion, 1);
      expect(PlayConsentedRequestPolicy.instructionCatalogVersion, 1);
    });
    test('18 purpose groundedExplanation', () {
      expect(
        PlayConsentedRequestPolicy.purpose,
        PlayConsentedRequestPurpose.groundedExplanation,
      );
    });
    test('19 lease no isActive field', () {
      final src = File(
        'lib/features/assistant/domain/play_consented_request_envelope/play_ai_authorization_lease.dart',
      ).readAsStringSync();
      expect(src.contains('bool isActive'), isFalse);
      expect(src.contains('final bool isActive'), isFalse);
    });
    test('20 consent map no destinationEligible', () {
      final m = _cproj('m1').toDeterministicMap();
      expect(m.containsKey('destinationEligible'), isFalse);
      expect(m.containsKey('isGrantedActive'), isFalse);
    });
    test('21 alreadyPrepared same ids', () {
      final a = prep('m1');
      final b = prep('m1', lease: a.lease, envelope: a.envelope);
      expect(b.status, PlayConsentedRequestStatus.alreadyPrepared);
      expect(b.lease!.id, a.lease!.id);
      expect(b.envelope!.id, a.envelope!.id);
    });
    test('22 alreadyPrepared reuses metric', () {
      final fac = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final a = fac.prepare(
        PlayConsentedRequestInput(
          playMessageId: 'm1',
          activeConsentGeneration: 1,
          packProjection: _pproj('m1'),
          consentProjection: _cproj('m1'),
          correlationId: 'c1',
        ),
      );
      final b = fac.prepare(
        PlayConsentedRequestInput(
          playMessageId: 'm1',
          activeConsentGeneration: 1,
          packProjection: _pproj('m1'),
          consentProjection: _cproj('m1'),
          existingLease: a.lease,
          existingEnvelope: a.envelope,
          correlationId: 'c1',
        ),
      );
      expect(b.observation.requestPreparationReused, 1);
      expect(b.observation.consentedRequestsPrepared, 1);
    });
    test('23 only lease existing', () {
      final a = prep('m1');
      expect(
        prep('m1', lease: a.lease).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('24 only envelope existing', () {
      final a = prep('m1');
      expect(
        prep('m1', envelope: a.envelope).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('25 stale lease generation', () {
      final a = prep('m1');
      expect(
        prep(
          'm1',
          lease: a.lease,
          envelope: a.envelope,
          consent: _cproj('m1', gen: 2),
          gen: 2,
        ).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('26 revoked never alreadyPrepared', () {
      final a = prep('m1');
      final c = _cproj('m1', decision: PlayAiConsentDecision.revoked);
      expect(
        prep('m1', consent: c, lease: a.lease, envelope: a.envelope).status,
        isNot(PlayConsentedRequestStatus.alreadyPrepared),
      );
    });
    test('27 map omits entry text', () {
      final m = prep('m1').envelope!.toDeterministicMap().toString();
      expect(m.contains('alpha fact envelope'), isFalse);
    });
    test('28 map omits instruction text', () {
      final m = prep('m1').toDeterministicMap().toString();
      expect(m.contains(PlayConsentedRequestPolicy.instructionText), isFalse);
    });
    test('29 segment pcrs prefix', () {
      expect(
        PlayConsentedRequestSegment.trustedInstruction().id.startsWith('pcrs|'),
        isTrue,
      );
    });
    test('30 contentDigest stable', () {
      final d1 = playConsentedRequestContentDigest('abc');
      final d2 = playConsentedRequestContentDigest('abc');
      expect(d1, d2);
    });
    test('31 different message different lease', () {
      expect(prep('m1').lease!.id, isNot(prep('m2').lease!.id));
    });
    test('32 inverted entries same pack map envelope', () {
      final a = PlayConsentedRequestProjectedEntry(
        kind: PlayConsentedRequestProjectedEntryKind.responseFact,
        support: PlayConsentedRequestProjectedSupport.supported,
        text: 'alpha fact one',
        truncated: false,
        opaqueSourceKeys: const ['aaaaaaaaaaaaaaaa'],
        opaqueEvidenceKeys: const [],
      );
      final b = PlayConsentedRequestProjectedEntry(
        kind: PlayConsentedRequestProjectedEntryKind.responseFact,
        support: PlayConsentedRequestProjectedSupport.structuralOnly,
        text: 'beta fact two',
        truncated: false,
        opaqueSourceKeys: const ['bbbbbbbbbbbbbbbb'],
        opaqueEvidenceKeys: const [],
      );
      final base = _pproj('m1');
      final forward = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: base.packId,
        integrityReportKey: base.integrityReportKey,
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entries: [a, b],
        correlationId: 'c1',
      );
      final inverted = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: forward.packId,
        integrityReportKey: forward.integrityReportKey,
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entries: [b, a],
        correlationId: 'c1',
      );
      expect(forward.toDeterministicMap(), inverted.toDeterministicMap());
      final r1 = prep('m1', pack: forward);
      final r2 = prep('m1', pack: inverted);
      expect(r1.envelope!.id, r2.envelope!.id);
    });
    test('33 localMock eligible derived', () {
      expect(_cproj('m1').isDestinationEligible, isTrue);
    });
    test('34 onDevice eligible derived', () {
      expect(
        _cproj(
          'm1',
          kind: PlayAiConsentDestinationKind.onDevice,
        ).isDestinationEligible,
        isTrue,
      );
    });
    test('35 remote derived ineligible', () {
      expect(
        _cproj(
          'm1',
          kind: PlayAiConsentDestinationKind.remoteProvider,
        ).isDestinationEligible,
        isFalse,
      );
    });
    test('36 structurally granted', () {
      expect(_cproj('m1').isStructurallyGrantedActive, isTrue);
    });
    test('37 digest file dedicated', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_stable_digest.dart',
        ).existsSync(),
        isTrue,
      );
    });
    test('38 observation file dedicated', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_observation.dart',
        ).existsSync(),
        isTrue,
      );
    });
    test('39 domain file count 16', () {
      expect(
        Directory(
          'lib/features/assistant/domain/play_consented_request_envelope',
        ).listSync().whereType<File>().length,
        16,
      );
    });
    test('40 catalog still 225', () {
      expect(LocalMockToolExecutor.catalog, hasLength(225));
    });
    test('41 no AssistantModelRequest in domain', () {
      for (final f in Directory(
        'lib/features/assistant/domain/play_consented_request_envelope',
      ).listSync().whereType<File>()) {
        expect(
          f.readAsStringSync().contains('AssistantModelRequest'),
          isFalse,
          reason: f.path,
        );
      }
    });
    test('42 no model_provider import', () {
      for (final f in Directory(
        'lib/features/assistant/domain/play_consented_request_envelope',
      ).listSync().whereType<File>()) {
        expect(f.readAsStringSync().contains('model_provider'), isFalse);
      }
    });
    test('43 pipeline untouched zero 023 refs', () {
      final src = File(
        'lib/features/assistant/presentation/play/play_local_pipeline.dart',
      ).readAsStringSync();
      expect(src.contains('ConsentedRequest'), isFalse);
      expect(src.contains('prepareConsented'), isFalse);
    });
    test('44 isValidFor true', () {
      final r = prep('m1');
      final c = _cproj('m1');
      expect(
        r.lease!.isValidFor(
          receiptId: c.receiptId,
          messageId: c.messageId,
          packId: c.packId,
          disclosureId: c.disclosureId,
          destinationId: c.destinationId,
          consentGeneration: c.consentGeneration,
          requestPolicyVersion: 1,
          instructionCatalogVersion: 1,
          envelope: r.envelope,
        ),
        isTrue,
      );
    });
    test('45 isValidFor false gen', () {
      final r = prep('m1');
      final c = _cproj('m1');
      expect(
        r.lease!.isValidFor(
          receiptId: c.receiptId,
          messageId: c.messageId,
          packId: c.packId,
          disclosureId: c.disclosureId,
          destinationId: c.destinationId,
          consentGeneration: 99,
          requestPolicyVersion: 1,
          instructionCatalogVersion: 1,
          envelope: r.envelope,
        ),
        isFalse,
      );
    });
    test('46 prepared requires both', () {
      expect(
        () => PlayConsentedRequestResult(
          status: PlayConsentedRequestStatus.prepared,
          observation: const PlayConsentedRequestObservation(
            consentedRequestsPrepared: 0,
            authorizationLeasesIssued: 0,
            requestSegmentsPrepared: 0,
            requestScalarsPrepared: 0,
            requestPreparationPrerequisiteFailures: 0,
            requestConsentRequired: 0,
            requestDestinationIneligible: 0,
            requestPreparationReused: 0,
            requestPreparationFallbacks: 0,
            requestPreparationsInvalidated: 0,
            requestPreparationsConsumed: 0,
            requestPreparationRequested: 0,
          ),
        ),
        throwsArgumentError,
      );
    });
    test('47 error status no payload', () {
      final r = prep('m1', enabled: false);
      expect(r.lease, isNull);
      expect(r.envelope, isNull);
    });
    test('48 bilateral corr conflict', () {
      expect(
        prep('m1', corr: 'other').status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('49 entry over 600 rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'x' * 601,
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('50 immutable segments', () {
      final segs = prep('m1').envelope!.segments;
      expect(() => (segs as List).add(segs.first), throwsUnsupportedError);
    });
    test('51 hasPreparedEnvelope true', () {
      expect(prep('m1').hasPreparedEnvelope, isTrue);
    });
    test('52 status label prepared', () {
      expect(PlayConsentedRequestStatus.prepared.labelPt, isNotEmpty);
    });
    test('53 status label capability', () {
      expect(PlayConsentedRequestStatus.capabilityDisabled.labelPt, isNotEmpty);
    });
    test('54 policy map hasInstructionText', () {
      expect(
        PlayConsentedRequestPolicy.instance
            .toDeterministicMap()['hasInstructionText'],
        true,
      );
    });
    test('55 maxEntries 32', () {
      expect(PlayConsentedRequestPolicy.maxEntries, 32);
    });
    test('56 maxScalarsPerEntry 600', () {
      expect(PlayConsentedRequestPolicy.maxScalarsPerEntry, 600);
    });
    test('57 maxContextScalars 12000', () {
      expect(PlayConsentedRequestPolicy.maxContextScalars, 12000);
    });
    test('58 pack projection map no raw playMessageId key text', () {
      expect(
        _pproj('m1').toDeterministicMap().containsKey('playMessageId'),
        isFalse,
      );
    });
    test('59 consent receiptId paic', () {
      expect(_cproj('m1').receiptId.startsWith('paic|'), isTrue);
    });
    test('60 disclosure paim in consent', () {
      expect(_cproj('m1').disclosureId.startsWith('paim|'), isTrue);
    });
    test('61 destination paid', () {
      expect(_cproj('m1').destinationId.startsWith('paid|'), isTrue);
    });
    test('62 pack pgcp', () {
      expect(_cproj('m1').packId.startsWith('pgcp|'), isTrue);
    });
    test('63 engine prepare class', () {
      expect(const LocalPlayConsentedRequestEngine(), isNotNull);
    });
    test('64 facade prepare', () {
      expect(
        LocalPlayConsentedRequestFacade(canPlayConsentedRequestEnvelope: true),
        isNotNull,
      );
    });
    test('65 barrel exports', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_envelope.dart',
        ).readAsStringSync().contains('export'),
        isTrue,
      );
    });
    test('66 doc exists', () {
      expect(
        File('docs/assistant/play_consented_request_envelope.md').existsSync(),
        isTrue,
      );
    });
    test('67 caps default false', () {
      expect(
        const AssistantCapabilities().canPlayConsentedRequestEnvelope,
        isFalse,
      );
    });
    test('68 localPlayUi enables 023', () {
      expect(
        AssistantCapabilities.localPlayUi().canPlayConsentedRequestEnvelope,
        isTrue,
      );
    });
    test('69 factory isolada off', () {
      expect(
        AssistantCapabilities.localPlayConsentedRequestEnvelope()
            .canPlayConsentedRequestEnvelope,
        isFalse,
      );
    });
    test('70 sortRank limitation 0', () {
      expect(PlayConsentedRequestProjectedEntryKind.limitation.sortRank, 0);
    });
    test('71 support conservative ranks', () {
      expect(
        PlayConsentedRequestProjectedSupport.structuralOnly.conservativeRank,
        2,
      );
    });
    test('72 destinationKind enum 3', () {
      expect(PlayConsentedRequestDestinationKind.values, hasLength(3));
    });
    test('73 decision enum 5', () {
      expect(PlayConsentedRequestDecision.values, hasLength(5));
    });
    test('74 purpose single', () {
      expect(PlayConsentedRequestPurpose.values, hasLength(1));
    });
    test('75 segment kinds 2', () {
      expect(PlayConsentedRequestSegmentKind.values, hasLength(2));
    });
    test('76 pack status usable', () {
      expect(PlayConsentedRequestProjectedPackStatus.ready.isUsable, isTrue);
    });
    test('77 observation counters keys', () {
      expect(
        prep('m1').observation.toDeterministicMap().containsKey(
          'requestPreparationRequested',
        ),
        isTrue,
      );
    });
    test('78 result map flags', () {
      expect(prep('m1').toDeterministicMap()['consumesConsent'], false);
    });
    test('79 lease map no isActive', () {
      expect(
        prep('m1').lease!.toDeterministicMap().containsKey('isActive'),
        isFalse,
      );
    });
    test('80 envelope segmentCount', () {
      expect(
        prep('m1').envelope!.toDeterministicMap()['segmentCount'],
        greaterThan(1),
      );
    });
    test('81 trusted instruction digest', () {
      expect(
        PlayConsentedRequestSegment.trustedInstruction().instructionDigest,
        isNotNull,
      );
    });
    test('82 untrusted content digest', () {
      expect(
        PlayConsentedRequestSegment.untrustedContext(
          entryKind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'z',
          truncated: false,
          opaqueSourceKeys: const [],
          opaqueEvidenceKeys: const [],
        ).contentDigest,
        isNotNull,
      );
    });
    test('83 adapter pack unique 021', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_pack_projection_adapter.dart',
        ).readAsStringSync().contains('play_grounded_context_pack'),
        isTrue,
      );
    });
    test('84 adapter consent unique 022', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_consent_projection_adapter.dart',
        ).readAsStringSync().contains('play_ai_disclosure_consent'),
        isTrue,
      );
    });
    test('85 engine no flutter', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_engine.dart',
        ).readAsStringSync().contains('package:flutter'),
        isFalse,
      );
    });
    test('86 facade captures engine throw as internalFallback', () {
      final facade = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
        engine: const _ThrowingEngine(),
      );
      final r = facade.prepare(
        PlayConsentedRequestInput(
          playMessageId: 'm1',
          activeConsentGeneration: 1,
          packProjection: _pproj('m1'),
          consentProjection: _cproj('m1'),
        ),
      );
      expect(r.status, PlayConsentedRequestStatus.internalFallback);
      expect(r.lease, isNull);
      expect(r.envelope, isNull);
      expect(r.observation.requestPreparationFallbacks, 1);
    });
    test('87 remainingUses granted 1', () {
      expect(_cproj('m1').remainingUses, 1);
    });
    test('88 denied remaining 0', () {
      expect(
        _cproj('m1', decision: PlayAiConsentDecision.denied).remainingUses,
        0,
      );
    });
    test('89 preparationInvalidated real empty payload', () {
      final facade = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final r = facade.markInvalidated();
      expect(r.status, PlayConsentedRequestStatus.preparationInvalidated);
      expect(r.lease, isNull);
      expect(r.envelope, isNull);
      expect(r.hasPreparedEnvelope, isFalse);
      expect(r.observation.requestPreparationsInvalidated, 1);
      expect(r.toDeterministicMap()['hasLease'], isFalse);
    });
    test('90 inventory domain dart 16', () {
      expect(
        Directory(
              'lib/features/assistant/domain/play_consented_request_envelope',
            )
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .length,
        16,
      );
    });
  });

  group('FEATURE-023 controller', () {
    Future<PlayConversationController> seeded() async {
      final caps = AssistantCapabilities.localPlayUi();
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe(capabilities: caps),
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await c.send('seed');
      return c;
    }

    test('91 prepare after grant', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      expect(c.hasPreparedConsentedRequest, isTrue);
      c.dispose();
    });
    test('92 double prepare alreadyPrepared path', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      final first = c.consentedRequestForMessage(id)!.envelope!.id;
      c.prepareConsentedAiRequest(messageId: id);
      expect(c.consentedRequestForMessage(id)!.envelope!.id, first);
      c.dispose();
    });
    test('93 revoke clears envelope', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      c.revokeAiConsent(messageId: id);
      expect(c.hasPreparedConsentedRequest, isFalse);
      expect(c.activeAuthorizationLease, isNull);
      expect(c.activeConsentedEnvelope, isNull);
      expect(
        c.consentedRequestForMessage(id)!.status,
        PlayConsentedRequestStatus.preparationInvalidated,
      );
      c.dispose();
    });
    test('94 clear clears envelope', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      c.clearConversation();
      expect(c.hasPreparedConsentedRequest, isFalse);
      c.dispose();
    });
    test('95 dispose clears', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      c.dispose();
      expect(c.hasPreparedConsentedRequest, isFalse);
    });
    test('96 historical cannot prepare', () async {
      final caps = AssistantCapabilities.localPlayUi();
      final pipe = _Pipe(capabilities: caps);
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: pipe,
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await c.send('a');
      final first = c.messages
          .lastWhere((m) => m.role == PlayMessageRole.play)
          .id;
      c.grantAiConsentOnce(messageId: first);
      await c.send('b');
      c.prepareConsentedAiRequest(messageId: first);
      expect(c.hasPreparedConsentedRequest, isFalse);
      c.dispose();
    });
    test('97 deny does not prepare', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.denyAiConsent(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      expect(c.hasPreparedConsentedRequest, isFalse);
      c.dispose();
    });
    test('98 without grant no prepare', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.prepareConsentedAiRequest(messageId: id);
      expect(c.hasPreparedConsentedRequest, isFalse);
      c.dispose();
    });
    test('99 new grant invalidates prepare', () async {
      final caps = AssistantCapabilities.localPlayUi();
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe(capabilities: caps),
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await c.send('a');
      final a = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: a);
      c.prepareConsentedAiRequest(messageId: a);
      expect(c.hasPreparedConsentedRequest, isTrue);
      await c.send('b');
      final b = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: b);
      expect(c.hasPreparedConsentedRequest, isFalse);
      expect(
        c.consentedRequestForMessage(a)!.status,
        PlayConsentedRequestStatus.preparationInvalidated,
      );
      c.dispose();
    });
    test('100 clearConsentedRequest sentinel works', () {
      final m = PlayMessageViewModel(
        id: 'x',
        role: PlayMessageRole.play,
        text: 't',
        createdAt: DateTime.utc(2026, 1, 1),
        consentedRequest: prep('m1'),
      );
      expect(m.copyWith(clearConsentedRequest: true).consentedRequest, isNull);
    });
    test('101 remainingUses still 1 after prepare', () async {
      final c = await seeded();
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      expect(c.activeGrantedReceipt!.remainingUses, 1);
      c.dispose();
    });
    test('102 invalidate count increments once', () async {
      final facade = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        pipeline: _Pipe(capabilities: AssistantCapabilities.localPlayUi()),
        clock: () => DateTime.utc(2026, 7, 25),
        consentedRequestFacade: facade,
      );
      await c.send('a');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      c.revokeAiConsent(messageId: id);
      expect(facade.snapshotObservation().requestPreparationsInvalidated, 1);
      c.revokeAiConsent(messageId: id);
      expect(facade.snapshotObservation().requestPreparationsInvalidated, 1);
      c.dispose();
    });
    test('103 no prepare in pipeline source', () {
      expect(
        File(
          'lib/features/assistant/presentation/play/play_local_pipeline.dart',
        ).readAsStringSync().contains('prepareConsentedAiRequest'),
        isFalse,
      );
    });
    test('104 cap off blocks prepare', () async {
      final facade = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: false,
      );
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi().copyWith(
          canPlayConsentedRequestEnvelope: false,
        ),
        pipeline: _Pipe(capabilities: AssistantCapabilities.localPlayUi()),
        clock: () => DateTime.utc(2026, 7, 25),
        consentedRequestFacade: facade,
      );
      await c.send('a');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      c.prepareConsentedAiRequest(messageId: id);
      expect(c.hasPreparedConsentedRequest, isFalse);
      expect(c.consentedRequestForMessage(id), isNull);
      expect(facade.snapshotObservation().requestPreparationRequested, 0);
      c.dispose();
    });
    test('105 VM fromResult canPrepare', () {
      final d = _disc('m1');
      final result = PlayAiConsentResult(
        status: PlayAiConsentStatus.consentGranted,
        disclosure: d,
        receipt: const LocalPlayAiConsentEngine().buildReceipt(
          messageId: 'm1',
          correlationId: 'c1',
          disclosure: d,
          consentGeneration: 1,
          decision: PlayAiConsentDecision.grantedOnce,
        ),
        observation: const PlayAiConsentObservation(
          aiDisclosuresPrepared: 1,
          aiDisclosurePrerequisiteFailures: 0,
          aiDestinationRequired: 0,
          aiDestinationIneligible: 0,
          aiConsentFallbacks: 0,
          aiDisclosuresViewed: 0,
          aiConsentGranted: 1,
          aiConsentDenied: 0,
          aiConsentRevoked: 0,
          aiConsentInvalidated: 0,
        ),
      );
      final vm = PlayAiConsentViewModel.fromResult(
        result,
        enabled: true,
        isActiveGrantForMessage: true,
        isCurrentConsentContext: true,
        prepareEnabled: true,
      );
      expect(vm.canPrepareRequest, isTrue);
    });
    test('106 VM hides prepare when already prepared', () {
      final d = _disc('m1');
      final result = PlayAiConsentResult(
        status: PlayAiConsentStatus.consentGranted,
        disclosure: d,
        receipt: const LocalPlayAiConsentEngine().buildReceipt(
          messageId: 'm1',
          correlationId: 'c1',
          disclosure: d,
          consentGeneration: 1,
          decision: PlayAiConsentDecision.grantedOnce,
        ),
        observation: const PlayAiConsentObservation(
          aiDisclosuresPrepared: 1,
          aiDisclosurePrerequisiteFailures: 0,
          aiDestinationRequired: 0,
          aiDestinationIneligible: 0,
          aiConsentFallbacks: 0,
          aiDisclosuresViewed: 0,
          aiConsentGranted: 1,
          aiConsentDenied: 0,
          aiConsentRevoked: 0,
          aiConsentInvalidated: 0,
        ),
      );
      final vm = PlayAiConsentViewModel.fromResult(
        result,
        enabled: true,
        isActiveGrantForMessage: true,
        isCurrentConsentContext: true,
        prepareEnabled: true,
        hasPreparedRequest: true,
      );
      expect(vm.canPrepareRequest, isFalse);
      expect(vm.showPreparedBanner, isTrue);
    });
    test('107 banner label', () {
      expect(
        PlayAiConsentViewModel.preparedBannerLabelPt,
        'Solicitação preparada — ainda não enviada',
      );
    });
    test('108 historical UI no prepare', () {
      final d = _disc('m1');
      final result = PlayAiConsentResult(
        status: PlayAiConsentStatus.consentGranted,
        disclosure: d,
        receipt: const LocalPlayAiConsentEngine().buildReceipt(
          messageId: 'm1',
          correlationId: 'c1',
          disclosure: d,
          consentGeneration: 1,
          decision: PlayAiConsentDecision.grantedOnce,
        ),
        observation: const PlayAiConsentObservation(
          aiDisclosuresPrepared: 1,
          aiDisclosurePrerequisiteFailures: 0,
          aiDestinationRequired: 0,
          aiDestinationIneligible: 0,
          aiConsentFallbacks: 0,
          aiDisclosuresViewed: 0,
          aiConsentGranted: 1,
          aiConsentDenied: 0,
          aiConsentRevoked: 0,
          aiConsentInvalidated: 0,
        ),
      );
      final vm = PlayAiConsentViewModel.fromResult(
        result,
        enabled: true,
        isActiveGrantForMessage: true,
        isCurrentConsentContext: false,
        prepareEnabled: true,
      );
      expect(vm.canPrepareRequest, isFalse);
    });
    test('109 busy disables prepare', () {
      final d = _disc('m1');
      final result = PlayAiConsentResult(
        status: PlayAiConsentStatus.consentGranted,
        disclosure: d,
        receipt: const LocalPlayAiConsentEngine().buildReceipt(
          messageId: 'm1',
          correlationId: 'c1',
          disclosure: d,
          consentGeneration: 1,
          decision: PlayAiConsentDecision.grantedOnce,
        ),
        observation: const PlayAiConsentObservation(
          aiDisclosuresPrepared: 1,
          aiDisclosurePrerequisiteFailures: 0,
          aiDestinationRequired: 0,
          aiDestinationIneligible: 0,
          aiConsentFallbacks: 0,
          aiDisclosuresViewed: 0,
          aiConsentGranted: 1,
          aiConsentDenied: 0,
          aiConsentRevoked: 0,
          aiConsentInvalidated: 0,
        ),
      );
      final vm = PlayAiConsentViewModel.fromResult(
        result,
        enabled: true,
        isActiveGrantForMessage: true,
        isCurrentConsentContext: true,
        prepareEnabled: true,
        isBusy: true,
      );
      expect(vm.canPrepareRequest, isFalse);
    });
    test('110 debug cap demoFriendly', () {
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: true,
        ).canPlayConsentedRequestEnvelopeDebug,
        isTrue,
      );
      expect(
        AssistantCapabilities.localPlayUi(
          demoFriendly: false,
        ).canPlayConsentedRequestEnvelopeDebug,
        isFalse,
      );
    });
    test('111 outside PlayModuleId', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_types.dart',
        ).readAsStringSync().contains('PlayModuleId'),
        isFalse,
      );
    });
    test('112 schema note 12 in doc', () {
      expect(
        File(
          'docs/assistant/play_consented_request_envelope.md',
        ).readAsStringSync().contains('Schema **12**'),
        isTrue,
      );
    });
    test('113 catalog 225 in doc', () {
      expect(
        File(
          'docs/assistant/play_consented_request_envelope.md',
        ).readAsStringSync().contains('225'),
        isTrue,
      );
    });
    test('114 no http in domain', () {
      for (final f in Directory(
        'lib/features/assistant/domain/play_consented_request_envelope',
      ).listSync().whereType<File>()) {
        final s = f.readAsStringSync().toLowerCase();
        expect(s.contains('http://') || s.contains('https://'), isFalse);
      }
    });
    test('115 copyWith retain consentedRequest', () {
      final r = prep('m1');
      final m = PlayMessageViewModel(
        id: 'x',
        role: PlayMessageRole.play,
        text: 't',
        createdAt: DateTime.utc(2026, 1, 1),
        consentedRequest: r,
      );
      expect(m.copyWith(text: 'u').consentedRequest, r);
    });
  });

  group('FEATURE-023 R1 behavioral', () {
    test('116 policyVersion 2 blocked', () {
      final base = _pproj('m1');
      final pack = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: base.packId,
        integrityReportKey: base.integrityReportKey,
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 2,
        budgetVersion: 1,
        entries: base.entries,
        correlationId: 'c1',
      );
      expect(
        prep('m1', pack: pack).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('117 budgetVersion 99 blocked', () {
      final base = _pproj('m1');
      final pack = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: base.packId,
        integrityReportKey: base.integrityReportKey,
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 99,
        entries: base.entries,
        correlationId: 'c1',
      );
      expect(
        prep('m1', pack: pack).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('118 pack consent policy divergent blocked', () {
      final consent = _cproj('m1');
      final divergent = PlayConsentedRequestConsentProjection(
        receiptId: consent.receiptId,
        messageId: consent.messageId,
        packId: consent.packId,
        disclosureId: consent.disclosureId,
        destinationId: consent.destinationId,
        decision: consent.decision,
        remainingUses: consent.remainingUses,
        consentGeneration: consent.consentGeneration,
        policyVersion: 2,
        budgetVersion: 1,
        destinationKind: consent.destinationKind,
        correlationId: 'c1',
      );
      expect(
        prep('m1', consent: divergent).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('119 forged envelope same lease rejected', () {
      final ok = prep('m1');
      final forged = PlayConsentedRequestEnvelope(
        lease: ok.lease!,
        segments: [
          PlayConsentedRequestSegment.trustedInstruction(),
          PlayConsentedRequestSegment.untrustedContext(
            entryKind: PlayConsentedRequestProjectedEntryKind.responseFact,
            support: PlayConsentedRequestProjectedSupport.supported,
            text: 'forged different text',
            truncated: false,
            opaqueSourceKeys: const ['cccccccccccccccc'],
            opaqueEvidenceKeys: const [],
          ),
        ],
        hasLimitations: false,
      );
      expect(forged.leaseId, ok.lease!.id);
      expect(forged.id, isNot(ok.envelope!.id));
      expect(
        prep('m1', lease: ok.lease, envelope: forged).status,
        PlayConsentedRequestStatus.prerequisitesUnavailable,
      );
    });
    test('120 whitespace text rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: '  leading',
          truncated: false,
          opaqueSourceKeys: const ['dddddddddddddddd'],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('121 NUL text rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'bad\u0000text',
          truncated: false,
          opaqueSourceKeys: const ['eeeeeeeeeeeeeeee'],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('122 control char rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'bad\u0007text',
          truncated: false,
          opaqueSourceKeys: const ['ffffffffffffffff'],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('123 invalid opaque key rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'ok text',
          truncated: false,
          opaqueSourceKeys: const ['not-hex'],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('124 duplicate opaque key rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'ok text',
          truncated: false,
          opaqueSourceKeys: const ['aaaaaaaaaaaaaaaa', 'aaaaaaaaaaaaaaaa'],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('125 structuralOnly sorts before supported', () {
      final a = PlayConsentedRequestProjectedEntry(
        kind: PlayConsentedRequestProjectedEntryKind.responseFact,
        support: PlayConsentedRequestProjectedSupport.supported,
        text: 'supported entry text',
        truncated: false,
        opaqueSourceKeys: const ['1111111111111111'],
        opaqueEvidenceKeys: const [],
      );
      final b = PlayConsentedRequestProjectedEntry(
        kind: PlayConsentedRequestProjectedEntryKind.responseFact,
        support: PlayConsentedRequestProjectedSupport.structuralOnly,
        text: 'structural entry text',
        truncated: false,
        opaqueSourceKeys: const ['2222222222222222'],
        opaqueEvidenceKeys: const [],
      );
      final base = _pproj('m1');
      final pack = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: base.packId,
        integrityReportKey: base.integrityReportKey,
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entries: [a, b],
        correlationId: 'c1',
      );
      expect(
        pack.entries.first.support,
        PlayConsentedRequestProjectedSupport.structuralOnly,
      );
      final env = prep('m1', pack: pack).envelope!;
      final untrusted = env.segments
          .where(
            (s) =>
                s.segmentKind ==
                PlayConsentedRequestSegmentKind.untrustedContextEntry,
          )
          .toList();
      expect(
        untrusted.first.support,
        PlayConsentedRequestProjectedSupport.structuralOnly,
      );
    });
    test('126 readyWithLimitations sets hasLimitations', () {
      final base = _pproj('m1');
      final pack = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: base.packId,
        integrityReportKey: base.integrityReportKey,
        projectedPackStatus:
            PlayConsentedRequestProjectedPackStatus.readyWithLimitations,
        policyVersion: 1,
        budgetVersion: 1,
        entries: [
          PlayConsentedRequestProjectedEntry(
            kind: PlayConsentedRequestProjectedEntryKind.responseFact,
            support: PlayConsentedRequestProjectedSupport.supported,
            text: 'no limitation kind entry',
            truncated: false,
            opaqueSourceKeys: const ['3333333333333333'],
            opaqueEvidenceKeys: const [],
          ),
        ],
        correlationId: 'c1',
      );
      expect(pack.hasLimitations, isTrue);
      expect(
        pack.entries.any(
          (e) => e.kind == PlayConsentedRequestProjectedEntryKind.limitation,
        ),
        isFalse,
      );
    });
    test('127 multiple trusted instructions rejected', () {
      final lease = prep('m1').lease!;
      expect(
        () => PlayConsentedRequestEnvelope(
          lease: lease,
          segments: [
            PlayConsentedRequestSegment.trustedInstruction(),
            PlayConsentedRequestSegment.trustedInstruction(),
          ],
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('128 entryCount derived from segments', () {
      final r = prep('m1');
      expect(r.envelope!.entryCount, r.envelope!.segments.length - 1);
    });
    test('129 adapter throw becomes fallback no UI exception', () async {
      final facade = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        pipeline: _Pipe(capabilities: AssistantCapabilities.localPlayUi()),
        clock: () => DateTime.utc(2026, 7, 25),
        consentedRequestFacade: facade,
        packProjectionAdapter: const _ThrowingPackAdapter(),
      );
      await c.send('a');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);
      expect(() => c.prepareConsentedAiRequest(messageId: id), returnsNormally);
      expect(c.hasPreparedConsentedRequest, isFalse);
      expect(c.hasActiveGrantedConsent, isTrue);
      expect(facade.snapshotObservation().requestPreparationFallbacks, 1);
      expect(c.isPreparingConsentedRequest, isFalse);
      c.dispose();
    });
    test('130 fallback allows retry on same controller', () async {
      final facade = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final flaky = _FlakyOncePackAdapter();
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        pipeline: _Pipe(capabilities: AssistantCapabilities.localPlayUi()),
        clock: () => DateTime.utc(2026, 7, 25),
        consentedRequestFacade: facade,
        packProjectionAdapter: flaky,
      );
      await c.send('a');
      final id = c.messages.lastWhere((m) => m.role == PlayMessageRole.play).id;
      c.grantAiConsentOnce(messageId: id);

      c.prepareConsentedAiRequest(messageId: id);
      expect(
        c.consentedRequestForMessage(id)!.status,
        PlayConsentedRequestStatus.internalFallback,
      );
      expect(c.hasPreparedConsentedRequest, isFalse);
      expect(c.activeAuthorizationLease, isNull);
      expect(c.activeConsentedEnvelope, isNull);
      expect(c.hasActiveGrantedConsent, isTrue);
      expect(facade.snapshotObservation().requestPreparationFallbacks, 1);
      expect(facade.snapshotObservation().consentedRequestsPrepared, 0);
      expect(facade.snapshotObservation().authorizationLeasesIssued, 0);

      c.prepareConsentedAiRequest(messageId: id);
      expect(c.hasPreparedConsentedRequest, isTrue);
      expect(
        c.consentedRequestForMessage(id)!.status,
        PlayConsentedRequestStatus.prepared,
      );
      expect(facade.snapshotObservation().requestPreparationFallbacks, 1);
      expect(facade.snapshotObservation().consentedRequestsPrepared, 1);
      expect(facade.snapshotObservation().authorizationLeasesIssued, 1);
      expect(flaky.calls, 2);
      c.dispose();
    });
    test('131 maps hide text recursively', () {
      final r = prep('m1');
      final encoded = r.toDeterministicMap().toString();
      expect(encoded.contains('alpha fact envelope'), isFalse);
      expect(
        encoded.contains(PlayConsentedRequestPolicy.instructionText),
        isFalse,
      );
      expect(encoded.contains('opaqueSourceKeys'), isTrue);
    });
    test('132 uncollapsed whitespace rejected', () {
      expect(
        () => PlayConsentedRequestProjectedEntry(
          kind: PlayConsentedRequestProjectedEntryKind.responseFact,
          support: PlayConsentedRequestProjectedSupport.supported,
          text: 'two  spaces',
          truncated: false,
          opaqueSourceKeys: const ['4444444444444444'],
          opaqueEvidenceKeys: const [],
        ),
        throwsArgumentError,
      );
    });
    test('133 alreadyPrepared when ids match rebuild', () {
      final first = prep('m1');
      final second = prep('m1', lease: first.lease, envelope: first.envelope);
      expect(second.status, PlayConsentedRequestStatus.alreadyPrepared);
    });
    test('134 debug VM no raw text', () {
      final r = prep('m1');
      final vm = PlayConsentedRequestDebugViewModel.fromResult(
        r,
        enabled: true,
      );
      final map = vm.toDeterministicMap().toString();
      expect(map.contains('alpha fact envelope'), isFalse);
      expect(vm.leaseId, r.lease!.id);
      expect(vm.envelopeId, r.envelope!.id);
    });
    test('135 truncated entry sets hasLimitations', () {
      final base = _pproj('m1');
      final pack = PlayConsentedRequestPackProjection(
        playMessageId: 'm1',
        packId: base.packId,
        integrityReportKey: base.integrityReportKey,
        projectedPackStatus: PlayConsentedRequestProjectedPackStatus.ready,
        policyVersion: 1,
        budgetVersion: 1,
        entries: [
          PlayConsentedRequestProjectedEntry(
            kind: PlayConsentedRequestProjectedEntryKind.responseFact,
            support: PlayConsentedRequestProjectedSupport.supported,
            text: 'truncated flag only',
            truncated: true,
            opaqueSourceKeys: const ['5555555555555555'],
            opaqueEvidenceKeys: const [],
          ),
        ],
        correlationId: 'c1',
      );
      expect(pack.hasLimitations, isTrue);
      expect(pack.hasTruncatedEntries, isTrue);
    });
    test('151 envelope only trusted rejected', () {
      final lease = prep('m1').lease!;
      expect(
        () => PlayConsentedRequestEnvelope(
          lease: lease,
          segments: [PlayConsentedRequestSegment.trustedInstruction()],
          hasLimitations: false,
        ),
        throwsArgumentError,
      );
    });
    test('152 factory inverted contexts same id and map', () {
      final lease = prep('m1').lease!;
      final trusted = PlayConsentedRequestSegment.trustedInstruction();
      final a = PlayConsentedRequestSegment.untrustedContext(
        entryKind: PlayConsentedRequestProjectedEntryKind.responseFact,
        support: PlayConsentedRequestProjectedSupport.supported,
        text: 'alpha ordered one',
        truncated: false,
        opaqueSourceKeys: const ['6666666666666666'],
        opaqueEvidenceKeys: const [],
      );
      final b = PlayConsentedRequestSegment.untrustedContext(
        entryKind: PlayConsentedRequestProjectedEntryKind.responseFact,
        support: PlayConsentedRequestProjectedSupport.structuralOnly,
        text: 'beta ordered two',
        truncated: false,
        opaqueSourceKeys: const ['7777777777777777'],
        opaqueEvidenceKeys: const [],
      );
      final forward = PlayConsentedRequestEnvelope(
        lease: lease,
        segments: [trusted, a, b],
        hasLimitations: false,
      );
      final inverted = PlayConsentedRequestEnvelope(
        lease: lease,
        segments: [b, a, trusted],
        hasLimitations: false,
      );
      expect(forward.id, inverted.id);
      expect(
        forward.segments.map((s) => s.id).toList(),
        inverted.segments.map((s) => s.id).toList(),
      );
      expect(forward.toDeterministicMap(), inverted.toDeterministicMap());
      expect(
        forward.segments[1].support,
        PlayConsentedRequestProjectedSupport.structuralOnly,
      );
    });
    test('153 limitation derives hasLimitations true', () {
      final lease = prep('m1').lease!;
      final env = PlayConsentedRequestEnvelope(
        lease: lease,
        segments: [
          PlayConsentedRequestSegment.trustedInstruction(),
          PlayConsentedRequestSegment.untrustedContext(
            entryKind: PlayConsentedRequestProjectedEntryKind.limitation,
            support: PlayConsentedRequestProjectedSupport.structuralOnly,
            text: 'limitation note here',
            truncated: false,
            opaqueSourceKeys: const ['8888888888888888'],
            opaqueEvidenceKeys: const [],
          ),
        ],
        hasLimitations: false,
      );
      expect(env.hasLimitations, isTrue);
    });
    test('154 truncated derives hasLimitations true', () {
      final lease = prep('m1').lease!;
      final env = PlayConsentedRequestEnvelope(
        lease: lease,
        segments: [
          PlayConsentedRequestSegment.trustedInstruction(),
          PlayConsentedRequestSegment.untrustedContext(
            entryKind: PlayConsentedRequestProjectedEntryKind.responseFact,
            support: PlayConsentedRequestProjectedSupport.supported,
            text: 'truncated context text',
            truncated: true,
            opaqueSourceKeys: const ['9999999999999999'],
            opaqueEvidenceKeys: const [],
          ),
        ],
        hasLimitations: false,
      );
      expect(env.hasLimitations, isTrue);
    });
    test('155 facade has no recordInvalidated API', () {
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_facade.dart',
        ).readAsStringSync().contains('recordInvalidated'),
        isFalse,
      );
      expect(
        File(
          'lib/features/assistant/domain/play_consented_request_envelope/play_consented_request_facade.dart',
        ).readAsStringSync().contains('markInvalidated'),
        isTrue,
      );
    });
  });

  group('FEATURE-024 preparationConsumed extensions', () {
    test('024-01 preparationConsumed not invalidated', () {
      final f = LocalPlayConsentedRequestFacade(
        canPlayConsentedRequestEnvelope: true,
      );
      final r = f.markPreparationConsumed();
      expect(r.status, PlayConsentedRequestStatus.preparationConsumed);
      expect(f.snapshotObservation().requestPreparationsInvalidated, 0);
      expect(f.snapshotObservation().requestPreparationsConsumed, 1);
    });
    test('024-02 consumed decision maps in projection adapter', () {
      final d = _disc('m1');
      final receipt = const LocalPlayAiConsentEngine().buildReceipt(
        messageId: 'm1',
        correlationId: 'c1',
        disclosure: d,
        consentGeneration: 1,
        decision: PlayAiConsentDecision.consumed,
      );
      final proj = const PlayConsentedRequestConsentProjectionAdapter().project(
        receipt: receipt,
        destinationKind: PlayAiConsentDestinationKind.localMock,
      )!;
      expect(proj.decision, PlayConsentedRequestDecision.consumed);
    });
  });
}
