import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

PlayEvidenceLinkAssociation _assoc({
  required PlayEvidenceLinkAssociationKind kind,
  String entityId = 'cli-1',
  List<String> evidenceItemIds = const [],
}) {
  final intent = PlayEvidenceLinkIntent.tryCreate(
    kindName: 'client',
    entityId: entityId,
  )!;
  final link = PlayEvidenceSourceLink(
    kind: PlayEvidenceAllowedEntityKind.client,
    entityId: entityId,
    intent: intent,
    structuredKeys: const ['k'],
  );
  return PlayEvidenceLinkAssociation(
    sourceLink: link,
    associationKind: kind,
    evidenceItemIds: evidenceItemIds,
  );
}

PlayEvidenceLinkCoverageResult _coverageResult({
  required List<PlayEvidenceLinkAssociation> associations,
  PlayEvidenceLinkCoverageStatus status =
      PlayEvidenceLinkCoverageStatus.available,
}) {
  final coverage = PlayEvidenceLinkCoverage(
    messageId: 'p-1',
    correlationId: 'c-1',
    associations: associations,
  );
  return PlayEvidenceLinkCoverageResult(
    status: status,
    coverage: coverage,
    observation: PlayEvidenceLinkCoverageObservation(
      linkCoverageBundlesBuilt: 1,
      toolReferencesSeen: associations.length,
      toolReferencesAccepted: associations.length,
      toolReferencesRejected: 0,
      duplicateLinksCollapsed: 0,
      exactEvidenceAssociations: associations
          .where(
            (a) =>
                a.associationKind ==
                PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
          )
          .length,
      consultedSourceLinks: associations
          .where(
            (a) =>
                a.associationKind ==
                PlayEvidenceLinkAssociationKind.consultedSource,
          )
          .length,
      linkCoverageEmpty: 0,
      linkCoverageFallbacks: 0,
    ),
  );
}

PlayMessageViewModel _playMessage({
  PlayEvidenceLinkCoverageResult? coverage,
  PlayGuidedFollowUpsResult? guided,
  PlayFollowUpContinuation? continuity,
}) {
  return PlayMessageViewModel(
    id: 'p-1',
    role: PlayMessageRole.play,
    text: 'Resposta PLAY de teste',
    createdAt: DateTime.utc(2026, 1, 1),
    evidenceLinkCoverage: coverage,
    guidedFollowUps: guided,
    followUpContinuation: continuity,
  );
}

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('63 panel absent if N=0', (tester) async {
    final empty = _coverageResult(associations: const []);
    // empty associations → hasPanelContent false
    final msg = _playMessage(coverage: empty);
    expect(msg.hasEvidenceLinkCoveragePanel, isFalse);
    await tester.pumpWidget(_wrap(PlayMessageBubble(message: msg)));
    expect(find.textContaining('Fontes consultadas'), findsNothing);
  });

  testWidgets('64 title Fontes consultadas (N)', (tester) async {
    final result = _coverageResult(
      associations: [
        _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
      ],
    );
    await tester.pumpWidget(
      _wrap(PlayEvidenceLinkCoveragePanel(messageId: 'p-1', result: result)),
    );
    expect(find.text('Fontes consultadas (1)'), findsOneWidget);
  });

  testWidgets('65 badge exact', (tester) async {
    final result = _coverageResult(
      associations: [
        _assoc(
          kind: PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
          evidenceItemIds: const ['pev|1'],
        ),
      ],
    );
    await tester.pumpWidget(
      _wrap(PlayEvidenceLinkCoveragePanel(messageId: 'p-1', result: result)),
    );
    await tester.tap(find.text('Fontes consultadas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Ligada à evidência'), findsOneWidget);
  });

  testWidgets('66 badge consulted + no claim', (tester) async {
    final result = _coverageResult(
      associations: [
        _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
      ],
    );
    await tester.pumpWidget(
      _wrap(PlayEvidenceLinkCoveragePanel(messageId: 'p-1', result: result)),
    );
    await tester.tap(find.text('Fontes consultadas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Fonte consultada'), findsOneWidget);
    expect(find.textContaining('não comprova a alegação'), findsWidgets);
  });

  testWidgets('67 Semantics panel/itens/ação', (tester) async {
    final result = _coverageResult(
      associations: [
        _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
      ],
    );
    await tester.pumpWidget(
      _wrap(PlayEvidenceLinkCoveragePanel(messageId: 'p-1', result: result)),
    );
    expect(
      tester.getSemantics(find.text('Fontes consultadas (1)')).label,
      'Fontes consultadas (1)',
    );
    await tester.tap(find.text('Fontes consultadas (1)'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Abrir origem'), findsOneWidget);
  });

  testWidgets('68 ellipsis/overflow', (tester) async {
    final result = _coverageResult(
      associations: [
        _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
      ],
    );
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 120,
          child: PlayEvidenceLinkCoveragePanel(
            messageId: 'p-1',
            result: result,
          ),
        ),
      ),
    );
    await tester.tap(find.textContaining('Fontes consultadas'));
    await tester.pumpAndSettle();
    final texts = tester.widgetList<Text>(find.byType(Text));
    expect(texts.any((t) => t.overflow == TextOverflow.ellipsis), isTrue);
  });

  testWidgets('69 Abrir origem uses pure resolver without open side effects', (
    tester,
  ) async {
    var opened = 0;
    final result = _coverageResult(
      associations: [
        _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
      ],
    );
    await tester.pumpWidget(
      _wrap(
        PlayEvidenceLinkCoveragePanel(
          messageId: 'p-1',
          result: result,
          onSourceOpened:
              ({required String messageId, required String sourceLinkId}) {
                opened++;
              },
        ),
      ),
    );
    await tester.tap(find.text('Fontes consultadas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir origem'), findsOneWidget);
    expect(opened, 0); // expand must not count
  });

  testWidgets('70 debug gated by capability', (tester) async {
    final caps = const AssistantCapabilities();
    expect(caps.canPlayEvidenceLinkCoverageDebug, isFalse);
    await tester.pumpWidget(
      _wrap(
        PlayEvidenceLinkCoverageDebugPanel(
          model: PlayEvidenceLinkCoverageDebugViewModel.fromResult(
            null,
            enabled: caps.canPlayEvidenceLinkCoverageDebug,
          ),
        ),
      ),
    );
    expect(find.textContaining('Evidence Link Coverage Debug'), findsNothing);
  });

  testWidgets('71 chips 017 / continuity 018 still render with 019', (
    tester,
  ) async {
    final followUps = PlayGuidedFollowUpsResult(
      status: PlayGuidedFollowUpsStatus.available,
      followUps: PlayGuidedFollowUpsSet(
        id: 'pgfs|p-1',
        messageId: 'p-1',
        correlationId: 'c-1',
        items: [
          PlayGuidedFollowUp(
            messageId: 'p-1',
            kind: PlayGuidedFollowUpKind.provideEventContext,
            triggers: const [
              PlayGuidedFollowUpTrigger(
                source: PlayGuidedFollowUpTriggerSource.limitation,
                code: 'insufficient_context',
                priorityRank: 1,
              ),
            ],
            priorityRank: 1,
          ),
        ],
        duplicatesCollapsed: 0,
      ),
      observation: const PlayGuidedFollowUpsObservation(
        guidedFollowUpSetsBuilt: 1,
        guidedFollowUpsBuilt: 1,
        guidedFollowUpDuplicatesCollapsed: 0,
        guidedFollowUpLimitedSets: 0,
        guidedFollowUpEmptySets: 0,
        guidedFollowUpFallbacks: 0,
      ),
    );
    final continuity = PlayFollowUpContinuation(
      anchor: PlayFollowUpAnchor(
        sourceMessageId: 'p-0',
        followUpId: followUps.followUps!.items.first.id,
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: const [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
      ),
      userMessageId: 'u-1',
      playMessageId: 'p-1',
      correlationId: 'c-1',
      status: PlayFollowUpContinuationStatus.attached,
    );
    final msg = _playMessage(
      coverage: _coverageResult(
        associations: [
          _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
        ],
      ),
      guided: followUps,
      continuity: continuity,
    );
    await tester.pumpWidget(_wrap(PlayMessageBubble(message: msg)));
    expect(find.textContaining('Fontes consultadas'), findsOneWidget);
    expect(msg.hasGuidedFollowUpsChips, isTrue);
    expect(msg.hasFollowUpContinuationMarker, isTrue);
    expect(find.byType(PlayFollowUpContinuationMarker), findsOneWidget);
    expect(find.byType(PlayGuidedFollowUpsChips), findsOneWidget);
  });

  testWidgets('77 expand/rebuild does not open; tap counts once', (
    tester,
  ) async {
    final openedKeys = <(String, String)>{};
    var openedCount = 0;
    final result = _coverageResult(
      associations: [
        _assoc(kind: PlayEvidenceLinkAssociationKind.consultedSource),
      ],
    );
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: PlayEvidenceLinkCoveragePanel(
              messageId: 'p-1',
              result: result,
              onSourceOpened:
                  ({required String messageId, required String sourceLinkId}) {
                    if (openedKeys.add((messageId, sourceLinkId))) {
                      openedCount++;
                    }
                  },
            ),
          ),
        ),
        GoRoute(
          path: '/clients/:id',
          builder: (context, state) => const Scaffold(body: Text('client')),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.tap(find.text('Fontes consultadas (1)'));
    await tester.pumpAndSettle();
    expect(openedCount, 0);
    await tester.pump(); // rebuild
    expect(openedCount, 0);
    await tester.tap(find.text('Abrir origem'));
    await tester.pumpAndSettle();
    expect(openedCount, 1);
    // Navigate back and re-open panel to tap again — still idempotent.
    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fontes consultadas (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir origem'));
    await tester.pumpAndSettle();
    expect(openedCount, 1);
  });
}
