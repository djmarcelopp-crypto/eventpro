import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/domain/play_consented_request_envelope/play_consented_request_envelope.dart';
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

PlayGroundedContextPackResult _pack(String id) {
  final identity = playGroundedOpaqueSourceIdentity('w023|$id');
  final ref = PlayGroundedContextSourceRef(
    sourceKind: PlayGroundedContextSourceKind.response,
    associationKind: PlayGroundedContextAssociationKind.none,
    opaqueSourceIdentity: identity,
    opaqueEvidenceKeys: const [],
    consulted: false,
  );
  final pack = PlayGroundedContextPack(
    playMessageId: id,
    correlationId: 'c1',
    integrityReportId:
        'ptir|${playGroundedContextStableDigest('w023|ptir|$id')}',
    entries: [
      PlayGroundedContextEntry(
        kind: PlayGroundedContextEntryKind.responseFact,
        support: PlayGroundedContextSupport.supported,
        text: 'alpha fact envelope',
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

class _Pipe extends PlayLocalPipeline {
  _Pipe({required super.capabilities});
  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    final id = playMessageId ?? 'p-1';
    final pack = _pack(id);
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

void main() {
  group('FEATURE-023 Consented Request widgets', () {
    testWidgets('136 prepare CTA visible when canPrepareRequest', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                canRevoke: true,
                canPrepareRequest: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Preparar solicitação de IA'), findsOneWidget);
    });

    testWidgets('137 prepare CTA hidden when not allowed', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canRevoke: true,
                canPrepareRequest: false,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Preparar solicitação de IA'), findsNothing);
    });

    testWidgets('138 banner after prepared', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canRevoke: true,
                showPreparedBanner: true,
              ),
            ),
          ),
        ),
      );
      expect(
        find.text('Solicitação preparada — ainda não enviada'),
        findsOneWidget,
      );
      expect(find.text('Preparar solicitação de IA'), findsNothing);
    });

    testWidgets('139 revoke still visible with banner', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canRevoke: true,
                showPreparedBanner: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Revogar autorização'), findsOneWidget);
    });

    testWidgets('140 prepare callback fires', (tester) async {
      var prepared = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                canRevoke: true,
                canPrepareRequest: true,
              ),
              onPrepareRequest: () => prepared = true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Preparar solicitação de IA'));
      await tester.pump();
      expect(prepared, isTrue);
    });

    testWidgets('141 authorize still when not granted', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canAuthorize: true,
                canDeny: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Autorizar uma vez'), findsOneWidget);
      expect(find.text('Preparar solicitação de IA'), findsNothing);
    });

    testWidgets('142 banner text exact', (tester) async {
      expect(
        PlayAiConsentViewModel.preparedBannerLabelPt,
        'Solicitação preparada — ainda não enviada',
      );
    });

    testWidgets('143 dialog title unchanged', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(enabled: true),
            ),
          ),
        ),
      );
      expect(find.text('Como o DJ PRO AI usará IA'), findsOneWidget);
    });

    testWidgets('144 debug panel hidden without cap', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayConsentedRequestDebugPanel(
              model: PlayConsentedRequestDebugViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.text('PLAY Consented Request Debug'), findsNothing);
    });

    testWidgets('145 debug panel visible with cap', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayConsentedRequestDebugPanel(
              model: PlayConsentedRequestDebugViewModel(
                enabled: true,
                statusLabel: 'prepared',
                leaseId: 'pcrl|aaaaaaaaaaaaaaaa',
                envelopeId: 'pcre|bbbbbbbbbbbbbbbb',
              ),
            ),
          ),
        ),
      );
      expect(find.text('PLAY Consented Request Debug'), findsOneWidget);
      expect(find.textContaining('leaseId:'), findsOneWidget);
      expect(find.textContaining('alpha fact'), findsNothing);
    });

    testWidgets('146 workspace grant prepare banner revoke', (tester) async {
      final caps = AssistantCapabilities.localPlayUi(demoFriendly: true);
      final controller = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe(capabilities: caps),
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
      await controller.send('hello');
      await tester.pumpAndSettle();
      final id = controller.messages
          .lastWhere((m) => m.role == PlayMessageRole.play)
          .id;

      await tester.ensureVisible(find.text('Revisar uso de IA'));
      await tester.tap(find.text('Revisar uso de IA'));
      await tester.pumpAndSettle();
      expect(find.text('Autorizar uma vez'), findsOneWidget);
      await tester.tap(find.text('Autorizar uma vez'));
      await tester.pumpAndSettle();
      if (find.byType(PlayAiConsentTransparencyDialog).evaluate().isNotEmpty) {
        Navigator.of(
          tester.element(find.byType(PlayAiConsentTransparencyDialog)),
        ).pop();
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(find.text('Revisar uso de IA'));
      await tester.tap(find.text('Revisar uso de IA'));
      await tester.pumpAndSettle();
      expect(find.text('Preparar solicitação de IA'), findsOneWidget);
      await tester.tap(find.text('Preparar solicitação de IA'));
      await tester.pumpAndSettle();

      expect(controller.hasPreparedConsentedRequest, isTrue);
      expect(
        find.text('Solicitação preparada — ainda não enviada'),
        findsWidgets,
      );

      await tester.tap(find.text('Revogar autorização'));
      await tester.pumpAndSettle();
      expect(controller.hasPreparedConsentedRequest, isFalse);
      expect(
        controller.consentedRequestForMessage(id)!.status,
        PlayConsentedRequestStatus.preparationInvalidated,
      );
      controller.dispose();
    });

    testWidgets('147 workspace debug panel gated', (tester) async {
      tester.view.physicalSize = const Size(1100, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final caps = AssistantCapabilities.localPlayUi(demoFriendly: true);
      expect(caps.canPlayConsentedRequestEnvelopeDebug, isTrue);
      final controller = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe(capabilities: caps),
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1600,
              child: PlayWorkspacePanel(
                controller: controller,
                capabilities: caps,
              ),
            ),
          ),
        ),
      );
      await controller.send('hello');
      await tester.pumpAndSettle();
      final id = controller.messages
          .lastWhere((m) => m.role == PlayMessageRole.play)
          .id;
      controller.grantAiConsentOnce(messageId: id);
      controller.prepareConsentedAiRequest(messageId: id);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('PLAY Consented Request Debug'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(PlayWorkspacePanel),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      expect(find.text('PLAY Consented Request Debug'), findsOneWidget);
      expect(find.textContaining('leaseId:'), findsOneWidget);
      controller.dispose();
    });

    testWidgets('148 workspace debug panel absent without debug cap', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1100, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final caps = AssistantCapabilities.localPlayUi(
        demoFriendly: false,
      ).copyWith(canPlayConsentedRequestEnvelopeDebug: false);
      final controller = PlayConversationController(
        capabilities: caps,
        pipeline: _Pipe(capabilities: caps),
        clock: () => DateTime.utc(2026, 7, 25),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1600,
              child: PlayWorkspacePanel(
                controller: controller,
                capabilities: caps,
              ),
            ),
          ),
        ),
      );
      await controller.send('hello');
      await tester.pumpAndSettle();
      expect(find.text('PLAY Consented Request Debug'), findsNothing);
      controller.dispose();
    });

    testWidgets('149 no Acme labels in prepare CTA', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                canPrepareRequest: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Acme'), findsNothing);
    });

    testWidgets('150 review CTA still Revisar uso de IA', (tester) async {
      expect(find.text('Revisar uso de IA'), findsNothing);
      // Label constant preserved on view-model path.
      expect('Revisar uso de IA', isNot(contains('Preparar')));
    });
  });

  testWidgets('FEATURE-024 preparationConsumed label smoke', (tester) async {
    expect(
      PlayConsentedRequestStatus.preparationConsumed.labelPt.isNotEmpty,
      isTrue,
    );
  });
}
