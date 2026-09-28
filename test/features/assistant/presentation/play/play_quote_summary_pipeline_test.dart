import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/domain/play_quote_summary/play_quote_summary.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quotes_play_quote_summary_adapter.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../quotes/fakes/fake_quote_repository.dart';
import '../../../quotes/quotes_test_helpers.dart';
import 'play_reply_expectations.dart';

void main() {
  group('RC-FIX-003 PLAY quote summary pipeline', () {
    final now = DateTime.utc(2026, 7, 30, 15);
    const smoke = 'Mostre um resumo do orçamento ORC-2026-0001';

    AssistantCapabilities playCaps({bool plan = true, bool execute = true}) =>
        AssistantCapabilities.localPlayUi().copyWith(
          canPlanStructuredQuoteRead: plan,
          canExecuteStructuredQuoteRead: execute,
        );

    Future<QuotesPlayQuoteSummaryAdapter> seededPort() async {
      final repository = FakeQuoteRepository();
      await repository.insert(
        sampleQuoteDraft(
          id: 'quote-secret-id',
          status: QuoteStatus.sent,
          createdAt: DateTime(2026, 1, 5),
          items: [sampleLineItem(name: 'DJ', quantity: 1)],
        ).copyWith(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Festa',
            type: 'Aniversário',
            date: DateTime(2026, 9, 1),
          ),
          validUntil: DateTime(2026, 8, 1),
          totalCents: 250000,
        ),
      );
      return QuotesPlayQuoteSummaryAdapter(
        repository: repository,
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );
    }

    test('smoke found — real summary, 014/015, no tool ids', () async {
      final port = await seededPort();
      final c014 = _Count014();
      final c015 = _Count015();
      final c019 = _Count019();
      final c016 = _Count016();
      final c017 = _Count017();
      final c018 = _Count018();
      final c020 = _Count020();
      final c021 = _Count021();
      final c022 = _Count022();

      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: port,
        clock: () => now,
        playResponseBuilderFacade: c014,
        playEvidenceExplorerFacade: c015,
        playEvidenceLinkCoverageFacade: c019,
        playDecisionBriefFacade: c016,
        playGuidedFollowUpsFacade: c017,
        playFollowUpContinuityFacade: c018,
        playTurnIntegrityFacade: c020,
        playGroundedContextPackFacade: c021,
        playAiConsentFacade: c022,
      );

      final result = await pipeline.process(smoke, playMessageId: 'p-smoke');

      expect(result.intentType, AssistantIntentType.readQuote);
      expect(result.toolId, isEmpty);
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expect(result.commercial, isNull);
      expect(result.replyText, contains('Resumo do orçamento ORC-2026-0001'));
      expect(result.replyText, contains('Cliente: Maria Silva'));
      expect(result.replyText, contains('Status: Enviado'));
      expect(result.replyText, contains('Total: R\$ 2.500,00'));
      expect(result.replyText, isNot(contains('ferramenta local')));
      expect(result.replyText, isNot(contains('assistant.commercialSummary')));
      expect(
        result.replyText,
        isNot(contains('assistant.operationalIntelligence')),
      );
      expect(result.replyText, isNot(contains('succeeded')));
      expect(result.replyText, isNot(contains('skipped')));
      expect(result.replyText, isNot(contains('quote-secret-id')));
      // FASE CONVERSACIONAL — o antigo "Nenhuma ação automática foi executada"
      // saiu da conversa; o que continua garantido é que o turno não anuncia
      // alteração alguma no ERP.
      expectConversationalReply(result.replyText);

      expect(c014.calls, 1);
      expect(c014.sawQuoteFact, isTrue);
      expect(c015.calls, 1);
      expect(c019.calls, 1);
      expect(c019.lastReferenceCount, 0);
      expect(c016.calls, 1);
      expect(c017.calls, 1);
      expect(c018.calls, 1);
      expect(c020.calls, 1);
      expect(c021.calls, 1);
      expect(c022.calls, 1);

      // Without injected destination: pack usable, disclosure blocked.
      expect(result.aiConsent?.status, PlayAiConsentStatus.destinationRequired);
      expect(result.aiConsent?.disclosure, isNull);
      expect(result.groundedContextPack?.pack, isNotNull);
      expect(result.groundedContextPack!.pack!.empty, isFalse);

      final evidence = result.evidenceExplorer;
      expect(evidence, isNotNull);
      final bundle = evidence!.bundle;
      expect(bundle, isNotNull);
      final descriptions = bundle!.allItems
          .map((i) => i.description)
          .join('\n');
      expect(descriptions, contains('ORC-2026-0001'));
      expect(descriptions, isNot(contains('quote-secret-id')));
      expect(bundle.linkIntentCount, 0);
      expect(
        bundle.allItems.every(
          (i) =>
              i.link.availability == PlayEvidenceLinkAvailability.unavailable,
        ),
        isTrue,
      );
    });

    test(
      'smoke found + localMock — disclosureReady, authorizeable pack',
      () async {
        final port = await seededPort();
        final destination = PlayAiConsentDestination.localMock();
        expect(destination.isEligible, isTrue);
        expect(destination.isExternal, isFalse);

        final pipeline = PlayLocalPipeline(
          capabilities: playCaps(),
          quoteSummaryPort: port,
          aiConsentDestination: destination,
          clock: () => now,
        );

        final result = await pipeline.process(smoke, playMessageId: 'p-mock');
        final replyBaseline = result.replyText;

        expect(result.intentType, AssistantIntentType.readQuote);
        expect(result.altersErp, isFalse);
        expect(result.executes, isFalse);
        expect(result.replyText, contains('Resumo do orçamento ORC-2026-0001'));
        expect(result.replyText, contains('Cliente: Maria Silva'));
        expect(result.replyText, contains('Total: R\$ 2.500,00'));

        final pack = result.groundedContextPack?.pack;
        expect(pack, isNotNull);
        expect(pack!.empty, isFalse);
        expect(
          result.groundedContextPack!.status ==
                  PlayGroundedContextPackStatus.ready ||
              result.groundedContextPack!.status ==
                  PlayGroundedContextPackStatus.readyWithLimitations,
          isTrue,
        );

        final consent = result.aiConsent;
        expect(consent, isNotNull);
        expect(consent!.status, PlayAiConsentStatus.disclosureReady);
        final disclosure = consent.disclosure;
        expect(disclosure, isNotNull);
        expect(disclosure!.entryCount, greaterThan(0));
        expect(disclosure.sourceCount, greaterThan(0));
        expect(disclosure.destination.isEligible, isTrue);
        expect(disclosure.destination.isExternal, isFalse);
        expect(
          disclosure.destination.kind,
          PlayAiConsentDestinationKind.localMock,
        );
        expect(
          disclosure.destination.toDeterministicMap()['causesTransmission'],
          isFalse,
        );
        expect(
          disclosure.destination.toDeterministicMap()['invokesProvider'],
          isFalse,
        );

        // Text reply unchanged vs destination-less path semantics.
        final withoutDest = await PlayLocalPipeline(
          capabilities: playCaps(),
          quoteSummaryPort: port,
          clock: () => now,
        ).process(smoke, playMessageId: 'p-baseline');
        expect(replyBaseline, withoutDest.replyText);

        // Authorization UI gate: eligible disclosureReady.
        final vm = PlayAiConsentViewModel.fromResult(
          consent,
          enabled: true,
          isCurrentConsentContext: true,
        );
        expect(vm.canAuthorize, isTrue);
        expect(vm.blockReason, isNull);
        expect(vm.entryCount, greaterThan(0));
        expect(vm.sourceCount, greaterThan(0));
      },
    );

    test('remoteProvider destination remains ineligible', () {
      final remote = PlayAiConsentDestination(
        kind: PlayAiConsentDestinationKind.remoteProvider,
        providerIdentityKey: playAiConsentOpaqueKey('provider|remote'),
        modelIdentityKey: playAiConsentOpaqueKey('model|remote'),
        region: PlayAiConsentRegion.brazil,
        retention: PlayAiConsentRetention.none,
        training: PlayAiConsentTraining.disabled,
        configRevision: PlayAiConsentConfigRevision.positiveInt(1),
      );
      expect(remote.isEligible, isFalse);
      expect(remote.isExternal, isTrue);
      expect(remote.toDeterministicMap()['causesTransmission'], isFalse);
    });

    test('real invalidNumber from ORC-26-1', () async {
      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: await seededPort(),
        clock: () => now,
      );
      final result = await pipeline.process('Mostre o orçamento ORC-26-1');
      expect(result.intentType, AssistantIntentType.readQuote);
      expect(result.replyText, contains('ORC-AAAA-NNNN'));
      expect(result.replyText, isNot(contains('ferramenta local')));
    });

    test('notFound / cap off / conflict / fallback / throwing port', () async {
      final emptyPort = QuotesPlayQuoteSummaryAdapter(
        repository: FakeQuoteRepository(),
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );

      Future<PlayPipelineResult> run(
        String text, {
        PlayQuoteSummaryPort? port,
        AssistantCapabilities? caps,
      }) {
        return PlayLocalPipeline(
          capabilities: caps ?? playCaps(),
          quoteSummaryPort: port ?? emptyPort,
          clock: () => now,
        ).process(text);
      }

      final notFound = await run('Mostre o orçamento ORC-2026-9999');
      expect(
        notFound.replyText,
        contains('Não encontrei o orçamento ORC-2026-9999'),
      );

      final capOff = await run(
        smoke,
        port: await seededPort(),
        caps: playCaps(plan: true, execute: false),
      );
      expect(capOff.replyText, contains('não está disponível'));

      final conflict = await run(
        smoke,
        port: _FakePort(
          const PlayQuoteSummaryDataIntegrityConflict('ORC-2026-0001'),
        ),
      );
      expect(conflict.replyText, contains('conflito de integridade'));
      expect(conflict.replyText, isNot(contains('quote-')));

      final fallback = await run(
        smoke,
        port: _FakePort(const PlayQuoteSummaryInternalFallback()),
      );
      expect(fallback.replyText, contains('Não foi possível concluir'));

      final throwing = await run(smoke, port: _ThrowingPort());
      expect(throwing.replyText, contains('Não foi possível concluir'));
      expect(throwing.replyText, isNot(contains('StateError')));
    });

    test('throwing port keeps controller usable on next turn', () async {
      final controller = PlayConversationController(
        capabilities: playCaps(),
        quoteSummaryPort: _ThrowingPort(),
        clock: () => now,
      );
      await controller.send(smoke);
      expect(
        controller.messages.last.text,
        contains('Não foi possível concluir'),
      );
      await controller.send('Bom dia');
      expect(controller.status.toString(), isNot(contains('error')));
      expect(controller.messages.length, greaterThanOrEqualTo(4));
      controller.dispose();
    });

    test('controller smoke without tool ids', () async {
      final port = await seededPort();
      final controller = PlayConversationController(
        capabilities: playCaps(),
        quoteSummaryPort: port,
        clock: () => now,
      );
      await controller.send(smoke);
      final text = controller.messages.last.text;
      expect(text, contains('Resumo do orçamento ORC-2026-0001'));
      expect(text, isNot(contains('assistant.commercialSummary')));
      expect(text, isNot(contains('ferramenta local')));
      expect(text, isNot(contains('quote-secret-id')));
      controller.dispose();
    });

    test('creation cue keeps createQuote and no tool id leak', () async {
      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: await seededPort(),
        clock: () => now,
      );
      final result = await pipeline.process(
        'Quero criar um orçamento para casamento ORC-2026-0001',
      );
      expect(result.intentType, AssistantIntentType.createQuote);
      // FASE CONVERSACIONAL — a resposta não usa o rótulo interno de intenção
      // ("Interpretei como criação de orçamento"), mas o turno continua sendo
      // createQuote e sem qualquer vazamento de ferramenta/id.
      expectConversationalReply(result.replyText);
      expect(result.replyText, isNot(contains('ferramenta local')));
      expect(result.replyText, isNot(contains('assistant.commercialSummary')));
      expect(result.replyText, isNot(contains('succeeded')));
    });

    test('spoken spaced number uses same resolver and real summary', () async {
      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: await seededPort(),
        clock: () => now,
      );
      const spoken = 'Mostre o orçamento 2026 0001';
      final result = await pipeline.process(spoken);
      expect(result.intentType, AssistantIntentType.readQuote);
      expect(result.replyText, contains('Resumo do orçamento ORC-2026-0001'));
      expect(result.replyText, contains('Cliente: Maria Silva'));
      expect(result.altersErp, isFalse);
    });

    test('orphan second pair rejects lookup (invalidNumber UX)', () async {
      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: await seededPort(),
        clock: () => now,
      );
      final result = await pipeline.process('orçamento 2026 0001 e 2026 0002');
      expect(result.intentType, AssistantIntentType.readQuote);
      expect(result.replyText, contains('ORC-AAAA-NNNN'));
      expect(
        result.replyText,
        isNot(contains('Resumo do orçamento ORC-2026-0001')),
      );
    });

    test('invalid spoken trails never reach ERP lookup', () async {
      final spy = _SpyPort();
      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: spy,
        clock: () => now,
      );
      for (final text in [
        'Mostre ORC 2026 0001ABC',
        'Mostre ORC 2026 0001-9',
        'Mostre ORC 2026 0001 9',
        'Mostre ORC 2026 00012',
        'Mostre o orçamento ORC-26-1',
      ]) {
        final result = await pipeline.process(text);
        expect(result.intentType, AssistantIntentType.readQuote, reason: text);
        expect(result.replyText, contains('ORC-AAAA-NNNN'), reason: text);
        expect(
          result.replyText,
          isNot(contains('Resumo do orçamento')),
          reason: text,
        );
      }
      expect(spy.calls, isEmpty);
    });

    test('valid spoken with punctuation reaches lookup once', () async {
      final spy = _SpyPort()
        ..result = PlayQuoteSummaryFound(
          PlayQuoteSummaryProjection(
            publicNumber: 'ORC-2026-0001',
            statusLabelPt: 'Enviado',
            clientName: 'Maria Silva',
          ),
        );
      final pipeline = PlayLocalPipeline(
        capabilities: playCaps(),
        quoteSummaryPort: spy,
        clock: () => now,
      );
      final result = await pipeline.process('Mostre ORC 2026 0001, confirme');
      expect(spy.calls, ['ORC-2026-0001']);
      expect(result.replyText, contains('Resumo do orçamento ORC-2026-0001'));
    });

    test('controller preserves original user text for spoken ORC', () async {
      final controller = PlayConversationController(
        capabilities: playCaps(),
        quoteSummaryPort: await seededPort(),
        clock: () => now,
      );
      const spoken = 'Mostre o orçamento 2026 0001';
      await controller.send(spoken);
      expect(controller.messages.first.text, spoken);
      expect(controller.messages.first.text, isNot(contains('ORC-2026-0001')));
      expect(
        controller.messages.last.text,
        contains('Resumo do orçamento ORC-2026-0001'),
      );
      controller.dispose();
    });

    test('projection immutability and validation', () {
      final mutable = [
        PlayQuoteSummaryItem(name: 'A', quantity: '1'),
        PlayQuoteSummaryItem(name: 'B', quantity: '2'),
      ];
      final projection = PlayQuoteSummaryProjection(
        publicNumber: 'ORC-2026-0001',
        statusLabelPt: 'Enviado',
        items: mutable,
      );
      mutable.add(PlayQuoteSummaryItem(name: 'C', quantity: '3'));
      expect(projection.items, hasLength(2));
      expect(
        () => projection.items.add(
          PlayQuoteSummaryItem(name: 'X', quantity: '1'),
        ),
        throwsUnsupportedError,
      );

      expect(
        () => PlayQuoteSummaryProjection(
          publicNumber: 'ORC-2026-0001',
          statusLabelPt: 'Enviado',
          items: [
            for (var i = 0; i < 6; i++)
              PlayQuoteSummaryItem(name: 'I$i', quantity: '1'),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayQuoteSummaryProjection(
          publicNumber: 'ORC-26-1',
          statusLabelPt: 'Enviado',
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayQuoteSummaryProjection(
          publicNumber: 'ORC-2026-0001',
          statusLabelPt: '  ',
        ),
        throwsArgumentError,
      );
      expect(
        () => PlayQuoteSummaryItem(name: ' ', quantity: '1'),
        throwsArgumentError,
      );
      expect(
        () => PlayQuoteSummaryProjection(
          publicNumber: 'ORC-2026-0001',
          statusLabelPt: 'Enviado',
          totalCents: -1,
        ),
        throwsArgumentError,
      );
    });
  });
}

class _FakePort implements PlayQuoteSummaryPort {
  _FakePort(this.result);
  final PlayQuoteSummaryLookupResult result;

  @override
  Future<PlayQuoteSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  }) async => result;
}

class _SpyPort implements PlayQuoteSummaryPort {
  final List<String> calls = [];
  PlayQuoteSummaryLookupResult result = const PlayQuoteSummaryInvalidNumber();

  @override
  Future<PlayQuoteSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  }) async {
    calls.add(publicNumber);
    return result;
  }
}

class _ThrowingPort implements PlayQuoteSummaryPort {
  @override
  Future<PlayQuoteSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  }) async {
    throw StateError('simulated port failure');
  }
}

class _Count014 extends LocalPlayResponseBuilderFacade {
  _Count014() : super(canPlayResponseBuilder: true);
  int calls = 0;
  bool sawQuoteFact = false;
  @override
  PlayResponseBuilderHandoff compose(PlayResponseCompositionInput input) {
    calls++;
    expect(input.playContext, isNotNull);
    sawQuoteFact = input.playContext!.summaries.any(
      (s) => s.contains('ORC-2026-0001'),
    );
    expect(sawQuoteFact, isTrue);
    return super.compose(input);
  }
}

class _Count015 extends LocalPlayEvidenceExplorerFacade {
  _Count015() : super(canPlayEvidenceExplorer: true);
  int calls = 0;
  @override
  PlayEvidenceExplorerResult explore(PlayEvidenceExplorerInput input) {
    calls++;
    return super.explore(input);
  }
}

class _Count019 extends LocalPlayEvidenceLinkCoverageFacade {
  _Count019() : super(canPlayEvidenceLinkCoverage: true);
  int calls = 0;
  int lastReferenceCount = -1;
  @override
  PlayEvidenceLinkCoverageResult compose(PlayEvidenceLinkCoverageInput input) {
    calls++;
    lastReferenceCount = input.references.length;
    return super.compose(input);
  }
}

class _Count016 extends LocalPlayDecisionBriefFacade {
  _Count016() : super(canPlayDecisionBrief: true);
  int calls = 0;
  @override
  PlayDecisionBriefResult compose(PlayDecisionBriefInput input) {
    calls++;
    return super.compose(input);
  }
}

class _Count017 extends LocalPlayGuidedFollowUpsFacade {
  _Count017() : super(canPlayGuidedFollowUps: true);
  int calls = 0;
  @override
  PlayGuidedFollowUpsResult compose(PlayGuidedFollowUpsInput input) {
    calls++;
    return super.compose(input);
  }
}

class _Count018 extends LocalPlayFollowUpContinuityFacade {
  _Count018() : super(canPlayFollowUpContinuity: true);
  int calls = 0;
  @override
  PlayFollowUpContinuationResult compose(PlayFollowUpContinuationInput input) {
    calls++;
    return super.compose(input);
  }
}

class _Count020 extends LocalPlayTurnIntegrityFacade {
  _Count020() : super(canPlayTurnIntegrity: true);
  int calls = 0;
  @override
  PlayTurnIntegrityResult compose(PlayTurnIntegrityInput input) {
    calls++;
    return super.compose(input);
  }
}

class _Count021 extends LocalPlayGroundedContextPackFacade {
  _Count021() : super(canPlayGroundedContextPack: true);
  int calls = 0;
  @override
  PlayGroundedContextPackResult compose(PlayGroundedContextPackInput input) {
    calls++;
    return super.compose(input);
  }
}

class _Count022 extends LocalPlayAiConsentFacade {
  _Count022() : super(canPlayAiConsent: true);
  int calls = 0;
  @override
  PlayAiConsentResult prepareDisclosure(PlayAiConsentPrepareInput input) {
    calls++;
    return super.prepareDisclosure(input);
  }
}
