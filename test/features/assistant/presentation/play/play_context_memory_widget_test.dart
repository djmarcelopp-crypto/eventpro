import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-011 Context Memory widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();
    final debugCaps = AssistantCapabilities.localPlayUi(demoFriendly: true);

    testWidgets('1 empty debug panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayContextMemoryDebugPanel(
              model: PlayContextMemoryDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Context Memory Debug'), findsOneWidget);
    });

    testWidgets('2 active context section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayContextMemoryDebugPanel(
              model: PlayContextMemoryDebugViewModel(
                enabled: true,
                mainSubject: 'Evento Alpha',
                entities: ['Evento: Alpha'],
                resolutionStatus: 'Resolved',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Contexto ativo'), findsOneWidget);
      expect(find.textContaining('Evento Alpha'), findsWidgets);
    });

    testWidgets('3 entities section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayContextMemoryDebugPanel(
              model: PlayContextMemoryDebugViewModel(
                enabled: true,
                mainSubject: 'Evento Alpha',
                entities: ['Evento: Alpha', 'Equipe: Norte'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Entidades'), findsOneWidget);
      expect(find.textContaining('Equipe: Norte'), findsOneWidget);
    });

    testWidgets('4 history section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayContextMemoryDebugPanel(
              model: PlayContextMemoryDebugViewModel(
                enabled: true,
                mainSubject: 'Evento Alpha',
                recentIntents: ['unknown'],
                recentModules: ['daily'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Histórico'), findsOneWidget);
      expect(find.textContaining('daily'), findsOneWidget);
    });

    testWidgets('5 resolution badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayContextMemoryDebugPanel(
              model: PlayContextMemoryDebugViewModel(
                enabled: true,
                mainSubject: 'Evento Alpha',
                resolutionStatus: 'Resolved',
                resolutionReason: 'Resolvido a partir do contexto da sessão',
                enrichedPhrase: 'Equipe do Evento Alpha: Norte',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Resolved'), findsOneWidget);
      expect(find.textContaining('Enriquecido:'), findsOneWidget);
    });

    testWidgets('6 debug capability disabled hides panel', (tester) async {
      final controller = PlayConversationController(
        capabilities: caps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(
              capabilities: caps,
              controller: controller,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Context Memory Debug'), findsNothing);
    });

    testWidgets('7 suggestion chip still works', (tester) async {
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 1200,
              child: PlayWorkspacePanel(
                capabilities: debugCaps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('DJ PRO AI'), findsWidgets);
    });

    testWidgets('8 pipeline creates context', (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1000,
              child: PlayWorkspacePanel(
                capabilities: debugCaps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await controller.send('Evento: Alpha; Equipe: Montagem Norte');
      await tester.pumpAndSettle();
      expect(controller.contextMemory, isNotNull);
      expect(controller.contextMemory!.entities, isNotEmpty);
      controller.dispose();
    });

    testWidgets('9 debug panel visible with flag', (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1000,
              child: PlayWorkspacePanel(
                capabilities: debugCaps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await controller.send('Evento: Alpha; Equipe: Norte');
      await tester.pumpAndSettle();
      expect(find.textContaining('Context Memory Debug'), findsWidgets);
      controller.dispose();
    });

    testWidgets('10 debug hidden without flag', (tester) async {
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final controller = PlayConversationController(
        capabilities: caps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1100,
              height: 1000,
              child: PlayWorkspacePanel(
                capabilities: caps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await controller.send('Evento: Alpha; Equipe: Norte');
      await tester.pumpAndSettle();
      expect(find.textContaining('Context Memory Debug'), findsNothing);
      expect(controller.contextMemory, isNotNull);
      controller.dispose();
    });

    testWidgets('11 resolves equipe in pipeline', (tester) async {
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 1400,
              child: PlayWorkspacePanel(
                capabilities: debugCaps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await controller.send('Evento: Alpha; Equipe: Montagem Norte');
      await controller.send('E a equipe?');
      await tester.pumpAndSettle();
      expect(controller.contextMemory!.contextResolved, isTrue);
      expect(
        controller.contextMemory!.enrichedPhrase,
        contains('Montagem Norte'),
      );
    });

    testWidgets('12 observability counters', (tester) async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
        observer: observer,
      );
      await controller.send('Evento: Alpha; Equipe: Norte');
      await controller.send('E a equipe?');
      expect(observer.records, isNotEmpty);
      expect(observer.records.last.contextCreated, greaterThanOrEqualTo(1));
      expect(observer.records.last.contextResolved, greaterThanOrEqualTo(1));
    });

    testWidgets('13 no overflow medium', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: PlayContextMemoryDebugPanel(
                model: PlayContextMemoryDebugViewModel(
                  enabled: true,
                  mainSubject: 'Evento Alpha',
                  entities: ['Evento: Alpha', 'Cliente: Beta', 'Equipe: Norte'],
                  recentIntents: ['unknown', 'check_schedule'],
                  recentModules: ['lifecycle', 'daily'],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('14 no overflow narrow', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: PlayContextMemoryDebugPanel(
                model: PlayContextMemoryDebugViewModel(
                  enabled: true,
                  mainSubject: 'Evento Alpha com nome bem longo para teste',
                  entities: [
                    'Evento: Alpha Super Long Name',
                    'Equipe: Montagem Norte Especial',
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

    testWidgets('15 clear conversation clears memory', (tester) async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
        observer: observer,
      );
      await controller.send('Evento: Alpha; Equipe: Norte');
      controller.clearConversation();
      expect(controller.contextMemory, isNull);
      expect(observer.records.last.contextCleared, greaterThanOrEqualTo(1));
    });

    testWidgets('scenario simple context', (tester) async {
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await controller.send('Evento: Alpha; Cliente: Beta');
      expect(controller.contextMemory!.mainSubject, contains('Alpha'));
      expect(
        controller.contextMemory!.entities.any((e) => e.contains('Cliente')),
        isTrue,
      );
    });

    testWidgets('scenario ambiguous context', (tester) async {
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await controller.send('Evento: Alpha');
      await controller.send('E agora?');
      expect(controller.contextMemory!.resolutionStatus, 'Ambiguous');
    });

    testWidgets('scenario reset context', (tester) async {
      final controller = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await controller.send('Evento: Alpha; Equipe: Norte');
      await controller.send('Mudando de assunto. Evento: Beta');
      expect(controller.contextMemory!.contextExpired, isTrue);
      expect(controller.contextMemory!.mainSubject, contains('Beta'));
    });
  });
}
