import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-013 Cross Module Insights widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();
    final debugCaps = AssistantCapabilities.localPlayUi(demoFriendly: true);

    testWidgets('1 empty debug panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(
        find.textContaining('Cross Module Insights Debug'),
        findsOneWidget,
      );
      expect(find.textContaining('Nenhuma relação'), findsOneWidget);
    });

    testWidgets('2 insights section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                insightCount: 1,
                insightLines: [
                  'CRITICAL · Inconsistência operacional · Lifecycle vs Prep',
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Insights'), findsOneWidget);
      expect(find.textContaining('Lifecycle vs Prep'), findsOneWidget);
    });

    testWidgets('3 relationships section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                insightCount: 1,
                relationships: ['Inconsistência operacional'],
                insightLines: ['x'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Relações'), findsOneWidget);
    });

    testWidgets('4 origins section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                insightCount: 1,
                sources: ['Lifecycle', 'Preparation'],
                insightLines: ['x'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Origens'), findsOneWidget);
      expect(find.textContaining('Lifecycle'), findsOneWidget);
    });

    testWidgets('5 severity section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                insightCount: 1,
                severities: ['CRITICAL', 'HIGH'],
                insightLines: ['x'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Severidade'), findsOneWidget);
      expect(find.textContaining('CRITICAL'), findsOneWidget);
    });

    testWidgets('6 debug hidden without flag', (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1000,
              child: PlayWorkspacePanel(capabilities: caps, controller: c),
            ),
          ),
        ),
      );
      await c.send('Insights entre módulos');
      await tester.pumpAndSettle();
      expect(find.textContaining('Cross Module Insights Debug'), findsNothing);
      c.dispose();
    });

    testWidgets('7 workspace renders', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1000,
              child: PlayWorkspacePanel(capabilities: debugCaps, controller: c),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('DJ PRO AI'), findsWidgets);
      c.dispose();
    });

    testWidgets('8 pipeline generates handoff', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send(
        'Correlação; energia pendente; Eventos hoje: A; Eventos hoje: B',
      );
      expect(c.crossModuleInsights, isNotNull);
      expect(c.crossModuleInsights!.generated, isTrue);
      c.dispose();
    });

    testWidgets('9 debug panel visible with flag', (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1000,
              child: PlayWorkspacePanel(capabilities: debugCaps, controller: c),
            ),
          ),
        ),
      );
      await c.send('Insights entre módulos; Eventos hoje: A; Eventos hoje: B');
      await tester.pumpAndSettle();
      expect(find.textContaining('Cross Module Insights Debug'), findsWidgets);
      c.dispose();
    });

    testWidgets('10 observability counters', (tester) async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
        observer: observer,
      );
      await c.send('Cross module insights');
      expect(observer.records.last.insightsGenerated, greaterThanOrEqualTo(1));
      c.dispose();
    });

    testWidgets('11 insight count badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                insightCount: 4,
                insightLines: ['a'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('4 insights'), findsOneWidget);
    });

    testWidgets('12 no overflow medium', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: PlayCrossModuleInsightsDebugPanel(
                model: PlayCrossModuleInsightsDebugViewModel(
                  enabled: true,
                  insightCount: 2,
                  sources: ['Lifecycle', 'Preparation', 'Daily'],
                  insightLines: [
                    'CRITICAL · Inconsistência · texto longo para layout',
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('13 no overflow narrow', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: PlayCrossModuleInsightsDebugPanel(
                model: PlayCrossModuleInsightsDebugViewModel(
                  enabled: true,
                  insightCount: 1,
                  insightLines: [
                    'entrada bem longa para validar overflow estreito no painel',
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('14 capability guard when disabled model', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: false,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Cross Module Insights Debug'), findsNothing);
    });

    testWidgets('15 clear conversation clears insights', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send('Correlação entre módulos');
      c.clearConversation();
      expect(c.crossModuleInsights, isNull);
      c.dispose();
    });

    testWidgets('scenario simple relation', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send('Insights entre módulos; Eventos hoje: A; Eventos hoje: B');
      expect(c.crossModuleInsights, isNotNull);
      expect(c.crossModuleInsights!.generated, isTrue);
      c.dispose();
    });

    testWidgets('scenario multiple relation request', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send(
        'Inconsistência entre módulos; energia pendente; cliente aguardando; '
        'Eventos hoje: A; Eventos hoje: B; risco crítico',
      );
      expect(c.crossModuleInsights!.generated, isTrue);
      c.dispose();
    });

    testWidgets('scenario no relation empty panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayCrossModuleInsightsDebugPanel(
              model: PlayCrossModuleInsightsDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Nenhuma relação'), findsOneWidget);
    });
  });
}
