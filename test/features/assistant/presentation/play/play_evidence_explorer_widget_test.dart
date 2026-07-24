import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayEvidenceExplorerResult _sampleResult({
  String messageId = 'p-1',
  int items = 2,
}) {
  final builtItems = <PlayEvidenceItem>[
    for (var i = 0; i < items; i++)
      PlayEvidenceItem(
        id: 'pev|$i',
        originalEvidenceId: 'er|$i',
        source: PlayEvidenceSourceRef(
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
        classification: i == 0
            ? PlayEvidenceClassification.fact
            : PlayEvidenceClassification.correlation,
        description:
            'Evidência demonstrativa número $i com texto longo o suficiente',
        evidenceAvailability: PlayEvidenceAvailability.available,
        link: const PlayEvidenceLink(
          availability: PlayEvidenceLinkAvailability.unavailable,
        ),
      ),
  ];
  final bundle = PlayEvidenceBundle(
    id: 'peb|demo',
    messageId: messageId,
    correlationId: 'corr-1',
    groups: [
      PlayEvidenceGroup(
        id: 'peg|1',
        section: const PlayEvidenceSectionRef(
          id: 'summary',
          kind: PlayResponseSectionKind.summary,
          displayOrder: 0,
        ),
        items: builtItems,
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
      evidenceItemsBuilt: 2,
      duplicateEvidenceCollapsed: 0,
      linkIntentsEmitted: 0,
      unavailableSources: 0,
      evidenceFallbacks: 0,
    ),
  );
}

void main() {
  group('FEATURE-015 PLAY Evidence Explorer widgets', () {
    testWidgets('1 chip shows evidence count', (tester) async {
      final result = _sampleResult();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayEvidenceExplorerPanel(result: result)),
        ),
      );
      expect(find.text('Ver evidências (2)'), findsOneWidget);
    });

    testWidgets('2 expand shows classification badges', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerPanel(result: _sampleResult()),
          ),
        ),
      );
      await tester.tap(find.text('Ver evidências (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Fato'), findsWidgets);
      expect(find.text('Correlação'), findsWidgets);
    });

    testWidgets('3 expand item reveals sem navegação', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerPanel(result: _sampleResult(items: 1)),
          ),
        ),
      );
      await tester.tap(find.text('Ver evidências (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detalhes'));
      await tester.pumpAndSettle();
      expect(find.text('Sem navegação'), findsOneWidget);
    });

    testWidgets('4 semantics label on chip', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerPanel(result: _sampleResult()),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.text('Ver evidências (2)')).label,
        'Ver evidências (2)',
      );
      handle.dispose();
    });

    testWidgets('5 overflow ellipsis on long description', (tester) async {
      final long = PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.available,
        observation: const PlayEvidenceExplorerObservation(
          evidenceBundlesBuilt: 1,
          evidenceGroupsBuilt: 1,
          evidenceItemsBuilt: 1,
          duplicateEvidenceCollapsed: 0,
          linkIntentsEmitted: 0,
          unavailableSources: 0,
          evidenceFallbacks: 0,
        ),
        bundle: PlayEvidenceBundle(
          id: 'peb|long',
          messageId: 'p-1',
          correlationId: null,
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
                  id: 'pev|long',
                  originalEvidenceId: 'er|1',
                  source: const PlayEvidenceSourceRef(
                    sourceType: 'playContext.summary',
                    sourceId: '',
                    label: 'Contexto',
                  ),
                  sections: const [
                    PlayEvidenceSectionRef(
                      id: 'summary',
                      kind: PlayResponseSectionKind.summary,
                      displayOrder: 0,
                    ),
                  ],
                  classification: PlayEvidenceClassification.fact,
                  description: 'X' * 400,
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
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: PlayEvidenceExplorerPanel(result: long),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ver evidências (1)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('6 empty debug panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerDebugPanel(
              model: PlayEvidenceExplorerDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(
        find.textContaining('PLAY Evidence Explorer Debug'),
        findsOneWidget,
      );
      expect(find.textContaining('Nenhum bundle'), findsOneWidget);
    });

    testWidgets('7 debug panel shows status and counts', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerDebugPanel(
              model: PlayEvidenceExplorerDebugViewModel(
                enabled: true,
                statusLabel: 'AVAILABLE',
                messageId: 'p-9',
                bundleId: 'peb|x',
                groupCount: 1,
                itemCount: 3,
                linkIntentCount: 0,
                unavailableSourceCount: 0,
                empty: false,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('AVAILABLE'), findsWidgets);
      expect(find.textContaining('p-9'), findsOneWidget);
      expect(find.textContaining('Itens: 3'), findsOneWidget);
    });

    testWidgets('8 message bubble shows evidence chip when panel content', (
      tester,
    ) async {
      final msg = PlayMessageViewModel(
        id: 'p-1',
        role: PlayMessageRole.play,
        text: 'Resumo do evento',
        createdAt: DateTime.utc(2026, 7, 23),
        evidenceExplorer: _sampleResult(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayMessageBubble(message: msg)),
        ),
      );
      expect(find.text('Ver evidências (2)'), findsOneWidget);
      expect(find.text('Resumo do evento'), findsOneWidget);
    });

    testWidgets('9 message bubble hides chip without panel content', (
      tester,
    ) async {
      final msg = PlayMessageViewModel(
        id: 'p-1',
        role: PlayMessageRole.play,
        text: 'Sem evidências',
        createdAt: DateTime.utc(2026, 7, 23),
        evidenceExplorer: const PlayEvidenceExplorerResult(
          status: PlayEvidenceExplorerStatus.noEvidence,
          observation: PlayEvidenceExplorerObservation(
            evidenceBundlesBuilt: 0,
            evidenceGroupsBuilt: 0,
            evidenceItemsBuilt: 0,
            duplicateEvidenceCollapsed: 0,
            linkIntentsEmitted: 0,
            unavailableSources: 0,
            evidenceFallbacks: 0,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayMessageBubble(message: msg)),
        ),
      );
      expect(find.textContaining('Ver evidências'), findsNothing);
    });

    testWidgets('10 panel viewed callback fires once on expand', (
      tester,
    ) async {
      var viewed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerPanel(
              result: _sampleResult(),
              onPanelViewed: () => viewed++,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ver evidências (2)'));
      await tester.pumpAndSettle();
      expect(viewed, 1);
      await tester.tap(find.text('Ver evidências (2)'));
      await tester.pumpAndSettle();
      // collapse does not increment again
      expect(viewed, 1);
    });

    testWidgets('11 item expanded callback', (tester) async {
      var expanded = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayEvidenceExplorerPanel(
              result: _sampleResult(items: 1),
              onItemExpanded: () => expanded++,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ver evidências (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detalhes'));
      await tester.pumpAndSettle();
      expect(expanded, 1);
    });

    testWidgets('12 unavailable origin badge', (tester) async {
      final result = PlayEvidenceExplorerResult(
        status: PlayEvidenceExplorerStatus.partial,
        observation: const PlayEvidenceExplorerObservation(
          evidenceBundlesBuilt: 1,
          evidenceGroupsBuilt: 1,
          evidenceItemsBuilt: 1,
          duplicateEvidenceCollapsed: 0,
          linkIntentsEmitted: 0,
          unavailableSources: 1,
          evidenceFallbacks: 0,
        ),
        bundle: PlayEvidenceBundle(
          id: 'peb|u',
          messageId: 'p-1',
          correlationId: null,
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
                  id: 'pev|u',
                  originalEvidenceId: 'er|u',
                  source: const PlayEvidenceSourceRef(
                    sourceType: 'unknown',
                    sourceId: '',
                    label: 'Desconhecido',
                  ),
                  sections: const [
                    PlayEvidenceSectionRef(
                      id: 'summary',
                      kind: PlayResponseSectionKind.summary,
                      displayOrder: 0,
                    ),
                  ],
                  classification: PlayEvidenceClassification.fact,
                  description: 'Origem quebrada',
                  evidenceAvailability: PlayEvidenceAvailability.unavailable,
                  link: const PlayEvidenceLink(
                    availability: PlayEvidenceLinkAvailability.unavailable,
                  ),
                ),
              ],
            ),
          ],
          limitations: const [],
          duplicateEvidenceCollapsed: 0,
          unavailableSourceCount: 1,
          linkIntentCount: 0,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayEvidenceExplorerPanel(result: result)),
        ),
      );
      await tester.tap(find.text('Ver evidências (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Origem indisponível'), findsOneWidget);
    });
  });
}
