import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-010 PLAY Orchestrator widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();
    final debugCaps = AssistantCapabilities.localPlayUi(demoFriendly: true);

    testWidgets('1 empty debug panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(enabled: true, empty: true),
            ),
          ),
        ),
      );
      expect(find.textContaining('Orchestrator Debug'), findsOneWidget);
    });

    testWidgets('2 plan section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(
                enabled: true,
                planKind: 'Sequential',
                planReason: 'montagem',
                modules: ['lifecycle', 'preparation'],
                totalDurationMs: 12,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Plano'), findsOneWidget);
      expect(find.textContaining('Sequential'), findsOneWidget);
    });

    testWidgets('3 modules section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(
                enabled: true,
                planKind: 'Parallel',
                modules: ['daily', 'commercial'],
                totalDurationMs: 5,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Módulos consultados'), findsOneWidget);
      expect(find.textContaining('daily'), findsOneWidget);
    });

    testWidgets('4 results section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(
                enabled: true,
                planKind: 'Single Module',
                modules: ['daily'],
                results: ['Daily Operations: ok (3ms)'],
                totalDurationMs: 3,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Resultados'), findsOneWidget);
    });

    testWidgets('5 tempo badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(
                enabled: true,
                planKind: 'Merged',
                modules: ['brain'],
                totalDurationMs: 42,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('42ms'), findsOneWidget);
    });

    testWidgets('6 debug capability disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canPlayOrchestratorDebug'), findsOneWidget);
    });

    testWidgets('7 empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.textContaining('Posso começar a montagem?'), findsNothing);
      expect(find.text('Fale ou digite o que precisa…'), findsOneWidget);
    });

    testWidgets('8 pipeline orchestrates simple', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      expect(c.orchestrator, isNotNull);
      expect(c.orchestrator!.modules, contains('daily'));
      expect(c.messages.last.text, contains('Nenhuma ação automática'));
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
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      expect(find.textContaining('Orchestrator Debug'), findsWidgets);
      c.dispose();
    });

    testWidgets('10 debug hidden without flag', (tester) async {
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
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      expect(find.textContaining('Orchestrator Debug'), findsNothing);
      c.dispose();
    });

    testWidgets('11 multi sequential montagem', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Posso começar a montagem?');
      await tester.pumpAndSettle();
      expect(c.orchestrator!.modules.length, greaterThanOrEqualTo(3));
      expect(c.lifecycle, isNotNull);
      expect(c.preparation, isNotNull);
      c.dispose();
    });

    testWidgets('12 observability counters', (tester) async {
      final obs = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: caps,
        clock: clock,
        observer: obs,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      final last = obs.records.last;
      expect(last.sessionStarted, greaterThan(0));
      expect(last.planBuilt, greaterThan(0));
      expect(last.sessionCompleted, greaterThan(0));
      c.dispose();
    });

    testWidgets('13 no overflow medium', (tester) async {
      tester.view.physicalSize = const Size(900, 1000);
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
              width: 900,
              height: 1000,
              child: PlayWorkspacePanel(capabilities: debugCaps, controller: c),
            ),
          ),
        ),
      );
      await c.send('Posso iniciar a montagem?');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    });

    testWidgets('14 no overflow narrow', (tester) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 1000,
              child: PlayWorkspacePanel(capabilities: caps, controller: c),
            ),
          ),
        ),
      );
      await c.send('Consulta múltipla do evento');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    });

    testWidgets('15 context lines in debug', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayOrchestratorDebugPanel(
              model: PlayOrchestratorDebugViewModel(
                enabled: true,
                planKind: 'Merged',
                modules: ['brain'],
                contextSummaryLines: ['Módulos: brain'],
                totalDurationMs: 8,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Contexto'), findsOneWidget);
    });

    testWidgets('scenario simple consultation', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      expect(c.orchestrator!.planKind, contains('Single'));
      expect(c.daily, isNotNull);
      c.dispose();
    });

    testWidgets('scenario multi consultation', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Consulta múltipla do evento');
      await tester.pumpAndSettle();
      expect(c.orchestrator!.modules.length, greaterThanOrEqualTo(2));
      expect(c.messages.last.text, contains('Nenhuma ação automática'));
      c.dispose();
    });

    testWidgets('scenario parallel consultation', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Consulta paralela');
      await tester.pumpAndSettle();
      expect(c.orchestrator!.planKind, contains('Parallel'));
      expect(c.orchestrator!.modules, isNotEmpty);
      c.dispose();
    });
  });
}
