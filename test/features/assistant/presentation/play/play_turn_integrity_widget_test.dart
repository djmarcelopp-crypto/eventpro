import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _obs015 = PlayEvidenceExplorerObservation(
  evidenceBundlesBuilt: 0,
  evidenceGroupsBuilt: 0,
  evidenceItemsBuilt: 0,
  duplicateEvidenceCollapsed: 0,
  linkIntentsEmitted: 0,
  unavailableSources: 0,
  evidenceFallbacks: 0,
);

PlayEvidenceItem _item(String id) {
  final intent = PlayEvidenceLinkIntent.tryCreate(
    kindName: 'client',
    entityId: 'cli-1',
  );
  return PlayEvidenceItem(
    id: id,
    originalEvidenceId: 'orig-$id',
    source: const PlayEvidenceSourceRef(
      sourceType: 'client',
      sourceId: 'cli-1',
      label: 'Label',
    ),
    sections: const [
      PlayEvidenceSectionRef(
        id: 'summary',
        kind: PlayResponseSectionKind.summary,
        displayOrder: 0,
      ),
    ],
    classification: PlayEvidenceClassification.fact,
    description: 'desc',
    evidenceAvailability: PlayEvidenceAvailability.available,
    link: PlayEvidenceLink(
      availability: intent != null
          ? PlayEvidenceLinkAvailability.available
          : PlayEvidenceLinkAvailability.unavailable,
      intent: intent,
    ),
  );
}

PlayEvidenceExplorerResult _evPartial() {
  const section = PlayEvidenceSectionRef(
    id: 'summary',
    kind: PlayResponseSectionKind.summary,
    displayOrder: 0,
  );
  return PlayEvidenceExplorerResult(
    status: PlayEvidenceExplorerStatus.partial,
    bundle: PlayEvidenceBundle(
      id: 'peb|p-1',
      messageId: 'p-1',
      correlationId: 'c-1',
      groups: [
        PlayEvidenceGroup(id: 'g1', section: section, items: [_item('ev-1')]),
      ],
      limitations: const [],
      duplicateEvidenceCollapsed: 0,
      unavailableSourceCount: 0,
      linkIntentCount: 1,
    ),
    observation: _obs015,
  );
}

PlayTurnIntegrityResult _result(PlayTurnIntegrityStatus status) {
  final facade = LocalPlayTurnIntegrityFacade(canPlayTurnIntegrity: true);
  if (status == PlayTurnIntegrityStatus.consistent) {
    return facade.compose(
      PlayTurnIntegrityInput(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        evidenceResult: PlayEvidenceExplorerResult(
          status: PlayEvidenceExplorerStatus.available,
          bundle: PlayEvidenceBundle(
            id: 'peb|p-1',
            messageId: 'p-1',
            correlationId: 'c-1',
            groups: [
              PlayEvidenceGroup(
                id: 'g1',
                section: const PlayEvidenceSectionRef(
                  id: 'summary',
                  kind: PlayResponseSectionKind.summary,
                  displayOrder: 0,
                ),
                items: [_item('ev-1')],
              ),
            ],
            limitations: const [],
            duplicateEvidenceCollapsed: 0,
            unavailableSourceCount: 0,
            linkIntentCount: 1,
          ),
          observation: _obs015,
        ),
      ),
    );
  }
  if (status == PlayTurnIntegrityStatus.consistentWithLimitations) {
    return facade.compose(
      PlayTurnIntegrityInput(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        evidenceResult: _evPartial(),
      ),
    );
  }
  if (status == PlayTurnIntegrityStatus.inconsistent) {
    return facade.compose(
      PlayTurnIntegrityInput(
        playMessageId: 'p-1',
        correlationId: 'c-1',
        evidenceResult: PlayEvidenceExplorerResult(
          status: PlayEvidenceExplorerStatus.available,
          observation: _obs015,
        ),
      ),
    );
  }
  return PlayTurnIntegrityResult(
    status: PlayTurnIntegrityStatus.internalFallback,
    observation: const PlayTurnIntegrityObservation(
      turnIntegrityReportsBuilt: 0,
      turnIntegrityConsistent: 0,
      turnIntegrityLimited: 0,
      turnIntegrityInconsistent: 0,
      turnIntegrityIssuesBuilt: 0,
      turnIntegrityErrors: 0,
      turnIntegrityWarnings: 0,
      turnIntegrityFallbacks: 1,
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  PlayTurnIntegrityResult result, {
  ValueChanged<String>? onPanelViewed,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PlayTurnIntegrityIndicator(
          messageId: 'p-1',
          result: result,
          onPanelViewed: onPanelViewed,
        ),
      ),
    ),
  );
}

void main() {
  group('FEATURE-020 Turn Integrity widgets', () {
    testWidgets('W01 consistent label', (tester) async {
      await _pump(tester, _result(PlayTurnIntegrityStatus.consistent));
      expect(find.text('Rastreabilidade consistente'), findsOneWidget);
    });

    testWidgets('W02 partial label', (tester) async {
      await _pump(
        tester,
        _result(PlayTurnIntegrityStatus.consistentWithLimitations),
      );
      expect(find.text('Rastreabilidade parcial'), findsOneWidget);
    });

    testWidgets('W03 inconsistent label', (tester) async {
      await _pump(tester, _result(PlayTurnIntegrityStatus.inconsistent));
      expect(find.text('Verificação estrutural necessária'), findsOneWidget);
    });

    testWidgets('W04 fallback label', (tester) async {
      await _pump(tester, _result(PlayTurnIntegrityStatus.internalFallback));
      expect(find.text('Validação estrutural indisponível'), findsOneWidget);
    });

    testWidgets('W05 tooltip present', (tester) async {
      await _pump(tester, _result(PlayTurnIntegrityStatus.consistent));
      expect(find.byType(Tooltip), findsOneWidget);
      final tip = tester.widget<Tooltip>(find.byType(Tooltip));
      expect(
        tip.message,
        'Validação estrutural; não confirma a veracidade dos dados.',
      );
    });

    testWidgets('W06 semantics label', (tester) async {
      await _pump(
        tester,
        _result(PlayTurnIntegrityStatus.consistentWithLimitations),
      );
      expect(
        tester.getSemantics(find.text('Rastreabilidade parcial')).label,
        'Rastreabilidade parcial',
      );
    });

    testWidgets('W07 expand increments callback once', (tester) async {
      var viewed = 0;
      await _pump(
        tester,
        _result(PlayTurnIntegrityStatus.consistentWithLimitations),
        onPanelViewed: (_) => viewed++,
      );
      await tester.tap(find.text('Rastreabilidade parcial'));
      await tester.pump();
      expect(viewed, 1);
      await tester.tap(find.text('Rastreabilidade parcial'));
      await tester.pump();
      // collapse then expand again would call again — widget itself not idempotent;
      // controller provides idempotency. Opening twice from closed counts 2 here.
      expect(viewed, 1); // second tap collapses (opening=false) — no increment
    });

    testWidgets('W08 consistent chip does not call viewed', (tester) async {
      var viewed = 0;
      await _pump(
        tester,
        _result(PlayTurnIntegrityStatus.consistent),
        onPanelViewed: (_) => viewed++,
      );
      await tester.tap(find.text('Rastreabilidade consistente'));
      await tester.pump();
      expect(viewed, 0);
    });

    testWidgets('W09 fallback does not call viewed', (tester) async {
      var viewed = 0;
      await _pump(
        tester,
        _result(PlayTurnIntegrityStatus.internalFallback),
        onPanelViewed: (_) => viewed++,
      );
      await tester.tap(find.text('Validação estrutural indisponível'));
      await tester.pump();
      expect(viewed, 0);
    });

    testWidgets('W10 debug panel gated', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayTurnIntegrityDebugPanel(
              model: PlayTurnIntegrityDebugViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('Turn Integrity Debug'), findsNothing);
    });

    testWidgets('W11 debug panel shows status', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayTurnIntegrityDebugPanel(
              model: PlayTurnIntegrityDebugViewModel.fromResult(
                _result(PlayTurnIntegrityStatus.consistentWithLimitations),
                enabled: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('PLAY Turn Integrity Debug'), findsOneWidget);
    });

    testWidgets('W12 overflow ellipsis on long label container', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(120, 800));
      await _pump(tester, _result(PlayTurnIntegrityStatus.inconsistent));
      expect(find.text('Verificação estrutural necessária'), findsOneWidget);
      await tester.binding.setSurfaceSize(null);
    });
  });
}
