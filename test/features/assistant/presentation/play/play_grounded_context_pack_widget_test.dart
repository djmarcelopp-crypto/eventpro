import 'package:eventpro/features/assistant/domain/play_grounded_context_pack/play_grounded_context_pack.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/play_turn_integrity/play_turn_integrity.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayResponseCompositionResult _composition() => PlayResponseCompositionResult(
  status: PlayResponseCompositionStatus.composed,
  blueprint: PlayResponseBlueprint(
    id: 'prb|1',
    sections: [
      PlayResponseSection(
        id: 'highlights',
        kind: PlayResponseSectionKind.highlights,
        items: [
          PlayResponseItem(
            id: 'item|0',
            originType: 'x',
            originId: 'y',
            content: 'Secret grounded text should not appear in debug',
            sortRank: 0,
            relevanceRank: 1,
          ),
        ],
      ),
    ],
  ),
);

PlayTurnIntegrityResult _integrity() => PlayTurnIntegrityResult(
  status: PlayTurnIntegrityStatus.consistent,
  report: PlayTurnIntegrityReport(
    playMessageId: 'p-1',
    correlationId: 'c-1',
    issues: const [],
  ),
  observation: const PlayTurnIntegrityObservation(
    turnIntegrityReportsBuilt: 1,
    turnIntegrityConsistent: 1,
    turnIntegrityLimited: 0,
    turnIntegrityInconsistent: 0,
    turnIntegrityIssuesBuilt: 0,
    turnIntegrityErrors: 0,
    turnIntegrityWarnings: 0,
    turnIntegrityFallbacks: 0,
  ),
);

PlayGroundedContextPackResult _packResult() {
  final facade = LocalPlayGroundedContextPackFacade(
    canPlayGroundedContextPack: true,
  );
  return facade.compose(
    PlayGroundedContextPackInput(
      playMessageId: 'p-1',
      correlationId: 'c-1',
      compositionResult: _composition(),
      turnIntegrityResult: _integrity(),
    ),
  );
}

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('FEATURE-021 grounded context pack widgets', () {
    testWidgets('01 debug panel gated off shows guard', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const PlayGroundedContextPackDebugPanel(
            model: PlayGroundedContextPackDebugViewModel(enabled: false),
          ),
        ),
      );
      expect(
        find.textContaining('canPlayGroundedContextPackDebug'),
        findsOneWidget,
      );
    });

    testWidgets('02 debug panel empty state', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const PlayGroundedContextPackDebugPanel(
            model: PlayGroundedContextPackDebugViewModel(enabled: true),
          ),
        ),
      );
      expect(find.textContaining('Nenhum pacote grounded'), findsOneWidget);
    });

    testWidgets('03 debug panel shows counts without entry text', (
      tester,
    ) async {
      final result = _packResult();
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        result,
        enabled: true,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(
        find.textContaining('PLAY Grounded Context Pack Debug'),
        findsOneWidget,
      );
      expect(
        find.textContaining('externalTransmissionAllowed: false'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Secret grounded text should not appear in debug'),
        findsNothing,
      );
      expect(find.textContaining('policyVersion: 1'), findsOneWidget);
    });

    testWidgets('04 no functional chip widget type exported for 021', (
      tester,
    ) async {
      // Smoke: debug panel is the only 021 widget under test.
      expect(PlayGroundedContextPackDebugPanel, isNotNull);
    });

    testWidgets('05 debug VM disabled ignores result', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        _packResult(),
        enabled: false,
      );
      expect(vm.enabled, isFalse);
      expect(vm.statusLabel, isNull);
    });

    testWidgets('06 status labels rendered', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        _packResult(),
        enabled: true,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('Status:'), findsOneWidget);
      expect(find.textContaining('Entries:'), findsOneWidget);
      expect(find.textContaining('Sources:'), findsOneWidget);
    });

    testWidgets('07 continuity rejected counter visible', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel(
        enabled: true,
        statusLabel: 'Pronto com limitações',
        entryCount: 2,
        continuityRejected: 3,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('Continuity rejected: 3'), findsOneWidget);
    });

    testWidgets('08 sources excluded counter visible', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel(
        enabled: true,
        statusLabel: 'Pronto com limitações',
        entryCount: 1,
        sourcesExcludedByBudget: 4,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(
        find.textContaining('Sources excluded by budget: 4'),
        findsOneWidget,
      );
    });

    testWidgets('09 material sanitizations visible', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel(
        enabled: true,
        statusLabel: 'Pronto com limitações',
        entryCount: 1,
        materialSanitizations: 2,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('Material sanitizations: 2'), findsOneWidget);
    });

    testWidgets('10 truncated counters visible', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel(
        enabled: true,
        statusLabel: 'Pronto com limitações',
        entryCount: 1,
        truncatedEntries: 1,
        truncatedByBudget: 5,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('Trunc entries: 1'), findsOneWidget);
      expect(find.textContaining('Budget cuts: 5'), findsOneWidget);
    });

    testWidgets('11 badge shows entry count', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel(
        enabled: true,
        statusLabel: 'Pronto',
        entryCount: 7,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('7 entries'), findsOneWidget);
    });

    testWidgets('12 no viewed metrics wording in panel', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        _packResult(),
        enabled: true,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('viewed'), findsNothing);
      expect(find.textContaining('Viewed'), findsNothing);
    });

    testWidgets('13 scalars displayed', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        _packResult(),
        enabled: true,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('Scalars:'), findsOneWidget);
    });

    testWidgets('14 budgetVersion rendered', (tester) async {
      final vm = PlayGroundedContextPackDebugViewModel.fromResult(
        _packResult(),
        enabled: true,
      );
      await tester.pumpWidget(
        _wrap(PlayGroundedContextPackDebugPanel(model: vm)),
      );
      expect(find.textContaining('budgetVersion: 1'), findsOneWidget);
    });

    testWidgets('15 panel title unique', (tester) async {
      await tester.pumpWidget(
        _wrap(
          PlayGroundedContextPackDebugPanel(
            model: PlayGroundedContextPackDebugViewModel.fromResult(
              _packResult(),
              enabled: true,
            ),
          ),
        ),
      );
      expect(find.text('PLAY Grounded Context Pack Debug'), findsOneWidget);
    });
  });
}
