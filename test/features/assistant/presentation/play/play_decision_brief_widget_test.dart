import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayDecisionBriefResult _sampleBrief({int attention = 2}) {
  final items = <PlayDecisionBriefItem>[
    for (var i = 0; i < attention; i++)
      PlayDecisionBriefItem(
        id: 'pdb|att|$i',
        title: 'Atencao item $i com texto longo o suficiente para ellipsis',
        originType: 'playContext.risk',
        originId: 'r$i',
        coverage: PlayDecisionBriefCoverage.unsupported,
        sectionKind: PlayDecisionBriefSectionKind.attention,
        sortRank: i,
        relevanceRank: 10,
      ),
  ];
  final brief = PlayDecisionBrief(
    id: 'pdb|demo',
    messageId: 'p-1',
    correlationId: 'c-1',
    sections: [
      PlayDecisionBriefSection(
        id: 'pdb-sec-attention',
        kind: PlayDecisionBriefSectionKind.attention,
        items: items,
      ),
      PlayDecisionBriefSection(
        id: 'pdb-sec-coverage',
        kind: PlayDecisionBriefSectionKind.evidenceCoverage,
        items: const [],
      ),
    ],
    coverageSummary: const PlayDecisionBriefCoverageSummary(
      evidenceItemCount: 0,
      availableCount: 0,
      unavailableCount: 0,
      unclassifiedCount: 0,
      linkIntentCount: 0,
      duplicateEvidenceCollapsed: 0,
      overall: PlayDecisionBriefCoverage.unsupported,
    ),
    overallCoverage: PlayDecisionBriefCoverage.unsupported,
    duplicateItemsCollapsed: 0,
  );
  return PlayDecisionBriefResult(
    status: PlayDecisionBriefStatus.partial,
    brief: brief,
    observation: const PlayDecisionBriefObservation(
      decisionBriefsBuilt: 1,
      decisionBriefSectionsBuilt: 2,
      decisionBriefItemsBuilt: 2,
      decisionBriefEvidenceRefsLinked: 0,
      decisionBriefDuplicatesCollapsed: 0,
      decisionBriefPartial: 1,
      decisionBriefFallbacks: 0,
    ),
  );
}

void main() {
  group('FEATURE-016 PLAY Decision Brief widgets', () {
    testWidgets('1 chip shows semantic item count', (tester) async {
      final result = _sampleBrief();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayDecisionBriefPanel(result: result)),
        ),
      );
      expect(find.text('Ver brief decisório (2)'), findsOneWidget);
    });

    testWidgets('2 expanding chip reveals section titles', (tester) async {
      final result = _sampleBrief();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayDecisionBriefPanel(result: result)),
        ),
      );
      await tester.tap(find.text('Ver brief decisório (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Atenção'), findsOneWidget);
      expect(find.text('Cobertura de evidências'), findsOneWidget);
    });

    testWidgets('3 expanding item fires interaction callback', (tester) async {
      var expanded = 0;
      final result = _sampleBrief(attention: 1);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayDecisionBriefPanel(
              result: result,
              onItemExpanded: () => expanded++,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ver brief decisório (1)'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.textContaining('Atencao item 0'),
      );
      await tester.pumpAndSettle();
      expect(expanded, 1);
    });

    testWidgets('4 coverage-only noBrief has no chip on message bubble', (
      tester,
    ) async {
      final brief = PlayDecisionBrief(
        id: 'pdb|cov',
        messageId: 'p-1',
        correlationId: null,
        sections: [
          PlayDecisionBriefSection(
            id: 'pdb-sec-coverage',
            kind: PlayDecisionBriefSectionKind.evidenceCoverage,
            items: const [],
          ),
        ],
        coverageSummary: const PlayDecisionBriefCoverageSummary(
          evidenceItemCount: 3,
          availableCount: 2,
          unavailableCount: 1,
          unclassifiedCount: 1,
          linkIntentCount: 0,
          duplicateEvidenceCollapsed: 0,
          overall: PlayDecisionBriefCoverage.partiallySupported,
        ),
        overallCoverage: PlayDecisionBriefCoverage.partiallySupported,
        duplicateItemsCollapsed: 0,
      );
      final res = PlayDecisionBriefResult(
        status: PlayDecisionBriefStatus.noBrief,
        brief: brief,
        observation: const PlayDecisionBriefObservation(
          decisionBriefsBuilt: 0,
          decisionBriefSectionsBuilt: 0,
          decisionBriefItemsBuilt: 0,
          decisionBriefEvidenceRefsLinked: 0,
          decisionBriefDuplicatesCollapsed: 0,
          decisionBriefPartial: 0,
          decisionBriefFallbacks: 0,
        ),
      );
      expect(res.hasPanelContent, isFalse);
      final message = PlayMessageViewModel(
        id: 'p-1',
        role: PlayMessageRole.play,
        text: 'Resposta PLAY',
        createdAt: DateTime.utc(2026, 7, 24),
        decisionBrief: res,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayMessageBubble(message: message)),
        ),
      );
      expect(find.textContaining('Ver brief decisório'), findsNothing);
    });

    testWidgets('5 debug panel gated by capability', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayDecisionBriefDebugPanel(
              model: const PlayDecisionBriefDebugViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canPlayDecisionBriefDebug'), findsOneWidget);
    });

    testWidgets('6 message bubble shows decision brief chip when present', (
      tester,
    ) async {
      final result = _sampleBrief(attention: 1);
      final message = PlayMessageViewModel(
        id: 'p-1',
        role: PlayMessageRole.play,
        text: 'Resposta PLAY',
        createdAt: DateTime.utc(2026, 7, 24),
        decisionBrief: result,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayMessageBubble(message: message)),
        ),
      );
      expect(find.text('Ver brief decisório (1)'), findsOneWidget);
    });

    testWidgets('7 semantic chip count ignores coverage', (tester) async {
      final result = _sampleBrief(attention: 2);
      expect(result.brief!.itemCount, 2);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayDecisionBriefPanel(result: result)),
        ),
      );
      expect(find.text('Ver brief decisório (2)'), findsOneWidget);
    });

    testWidgets('8 panel viewed callback fires once on expand', (tester) async {
      var viewed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayDecisionBriefPanel(
              result: _sampleBrief(),
              onPanelViewed: () => viewed++,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ver brief decisório (2)'));
      await tester.pumpAndSettle();
      expect(viewed, 1);
      await tester.tap(find.text('Ver brief decisório (2)'));
      await tester.pumpAndSettle();
      // collapse does not re-fire viewed
      expect(viewed, 1);
    });

    testWidgets('9 two panels preserve expansion per messageId', (tester) async {
      final a = _sampleBrief(attention: 1);
      final b = PlayDecisionBriefResult(
        status: PlayDecisionBriefStatus.partial,
        brief: PlayDecisionBrief(
          id: 'pdb|b',
          messageId: 'p-2',
          correlationId: null,
          sections: [
            PlayDecisionBriefSection(
              id: 'pdb-sec-attention',
              kind: PlayDecisionBriefSectionKind.attention,
              items: [
                PlayDecisionBriefItem(
                  id: 'pdb|att|b0',
                  title: 'Segundo brief item distinto',
                  originType: 'playContext.risk',
                  originId: 'rb',
                  coverage: PlayDecisionBriefCoverage.unsupported,
                  sectionKind: PlayDecisionBriefSectionKind.attention,
                  sortRank: 0,
                  relevanceRank: 10,
                ),
              ],
            ),
          ],
          coverageSummary: const PlayDecisionBriefCoverageSummary(
            evidenceItemCount: 0,
            availableCount: 0,
            unavailableCount: 0,
            unclassifiedCount: 0,
            linkIntentCount: 0,
            duplicateEvidenceCollapsed: 0,
            overall: PlayDecisionBriefCoverage.unsupported,
          ),
          overallCoverage: PlayDecisionBriefCoverage.unsupported,
          duplicateItemsCollapsed: 0,
        ),
        observation: const PlayDecisionBriefObservation(
          decisionBriefsBuilt: 1,
          decisionBriefSectionsBuilt: 1,
          decisionBriefItemsBuilt: 1,
          decisionBriefEvidenceRefsLinked: 0,
          decisionBriefDuplicatesCollapsed: 0,
          decisionBriefPartial: 1,
          decisionBriefFallbacks: 0,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                PlayMessageBubble(
                  key: const ValueKey('p-1'),
                  message: PlayMessageViewModel(
                    id: 'p-1',
                    role: PlayMessageRole.play,
                    text: 'Msg 1',
                    createdAt: DateTime.utc(2026, 7, 24),
                    decisionBrief: a,
                  ),
                ),
                PlayMessageBubble(
                  key: const ValueKey('p-2'),
                  message: PlayMessageViewModel(
                    id: 'p-2',
                    role: PlayMessageRole.play,
                    text: 'Msg 2',
                    createdAt: DateTime.utc(2026, 7, 24),
                    decisionBrief: b,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Ver brief decisório (1)'), findsNWidgets(2));
      await tester.tap(find.text('Ver brief decisório (1)').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Atencao item 0'), findsOneWidget);
      expect(find.textContaining('Segundo brief item'), findsNothing);
      await tester.tap(find.text('Ver brief decisório (1)').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Atencao item 0'), findsOneWidget);
      expect(find.textContaining('Segundo brief item'), findsOneWidget);
    });

  });
}