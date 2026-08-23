import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-012 Executive Timeline widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();
    final debugCaps = AssistantCapabilities.localPlayUi(demoFriendly: true);

    testWidgets('1 empty debug panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Executive Timeline Debug'), findsOneWidget);
      expect(find.textContaining('Timeline vazia'), findsOneWidget);
    });

    testWidgets('2 timeline section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                entryCount: 2,
                sectionLabels: ['2026-07-23'],
                entryLines: ['08:00:00 · Agenda · INFO · Alpha'],
                sources: ['Agenda'],
                generated: true,
                sorted: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Timeline'), findsWidgets);
      expect(find.textContaining('2026-07-23'), findsOneWidget);
    });

    testWidgets('3 entries section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                entryCount: 1,
                entryLines: ['09:00:00 · Daily · HIGH · Alerta'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Entradas'), findsOneWidget);
      expect(find.textContaining('Alerta'), findsOneWidget);
    });

    testWidgets('4 origin section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                entryCount: 3,
                sources: ['Lifecycle', 'Daily', 'Event Brain'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Origem'), findsOneWidget);
      expect(find.textContaining('Lifecycle'), findsOneWidget);
    });

    testWidgets('5 sort order label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                entryCount: 1,
                entryLines: ['x'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Ordenação'), findsOneWidget);
      expect(find.textContaining('prioridade'), findsOneWidget);
    });

    testWidgets('6 debug capability disabled hides panel', (tester) async {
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
      await tester.pumpAndSettle();
      expect(find.textContaining('Executive Timeline Debug'), findsNothing);
      c.dispose();
    });

    testWidgets('7 suggestion still renders', (tester) async {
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

    testWidgets('8 pipeline generates timeline', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send('Linha do tempo; Eventos hoje: Alpha; Evento: Alpha');
      expect(c.executiveTimeline, isNotNull);
      expect(c.executiveTimeline!.generated, isTrue);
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
      await c.send('Linha do tempo; Eventos hoje: Alpha');
      await tester.pumpAndSettle();
      expect(find.textContaining('Executive Timeline Debug'), findsWidgets);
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
      await c.send('Linha do tempo; Eventos hoje: Alpha');
      await tester.pumpAndSettle();
      expect(find.textContaining('Executive Timeline Debug'), findsNothing);
      expect(c.executiveTimeline, isNotNull);
      c.dispose();
    });

    testWidgets('11 observability counters', (tester) async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
        observer: observer,
      );
      await c.send('Timeline do evento; Eventos hoje: Alpha');
      expect(observer.records.last.timelineGenerated, greaterThanOrEqualTo(1));
      expect(observer.records.last.timelineSorted, greaterThanOrEqualTo(1));
      c.dispose();
    });

    testWidgets('12 tempo badges on panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                entryCount: 2,
                entryLines: ['a', 'b'],
                generated: true,
                sorted: true,
                merged: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('gerado=true'), findsOneWidget);
      expect(find.textContaining('merged=true'), findsOneWidget);
    });

    testWidgets('13 no overflow medium', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: PlayExecutiveTimelineDebugPanel(
                model: PlayExecutiveTimelineDebugViewModel(
                  enabled: true,
                  entryCount: 3,
                  sources: ['Lifecycle', 'Preparation', 'Daily'],
                  entryLines: [
                    '08:00 · Lifecycle · MEDIUM · Fase',
                    '09:00 · Daily · HIGH · Alerta longo demais para layout',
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

    testWidgets('14 no overflow narrow', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              child: PlayExecutiveTimelineDebugPanel(
                model: PlayExecutiveTimelineDebugViewModel(
                  enabled: true,
                  entryCount: 1,
                  entryLines: [
                    'entrada com texto bem longo para validar overflow estreito',
                  ],
                  sources: ['Event Brain'],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('15 entry count badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                entryCount: 7,
                entryLines: ['x'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('7 entradas'), findsOneWidget);
    });

    testWidgets('scenario simple event', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send('Linha do tempo; Eventos hoje: Casamento Alpha');
      expect(c.executiveTimeline!.entryCount, greaterThan(0));
      expect(c.executiveTimeline!.sources, isNotEmpty);
      c.dispose();
    });

    testWidgets('scenario full timeline', (tester) async {
      final c = PlayConversationController(
        capabilities: debugCaps,
        clock: clock,
      );
      await c.send(
        'Cronologia; Evento: Alpha; Equipe: Norte; Eventos hoje: Alpha; '
        'energia pendente; cliente aguardando',
      );
      expect(c.executiveTimeline!.merged, isTrue);
      expect(c.executiveTimeline!.entryCount, greaterThan(1));
      c.dispose();
    });

    testWidgets('scenario empty timeline', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayExecutiveTimelineDebugPanel(
              model: PlayExecutiveTimelineDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Timeline vazia'), findsOneWidget);
    });
  });
}
