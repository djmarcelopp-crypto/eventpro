import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'play_reply_expectations.dart';

void main() {
  group('FEATURE-008 Event Preparation widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();

    testWidgets('1 empty panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(enabled: true, empty: true),
            ),
          ),
        ),
      );
      expect(find.textContaining('Preparação'), findsOneWidget);
    });

    testWidgets('2 readiness section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(
                enabled: true,
                readinessPercent: 92,
                readinessLabel: 'READY',
                summary: 'Prontidão de Alpha: 92% (READY).',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('92%'), findsWidgets);
      expect(find.textContaining('Readiness'), findsOneWidget);
    });

    testWidgets('3 checklist section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(
                enabled: true,
                readinessPercent: 50,
                readinessLabel: 'PARTIAL',
                summary: 'ok',
                checklist: ['READY · Local: confirmado'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Checklist'), findsOneWidget);
      expect(find.textContaining('Local'), findsOneWidget);
    });

    testWidgets('4 categories section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(
                enabled: true,
                readinessPercent: 40,
                readinessLabel: 'ATTENTION',
                summary: 'ok',
                categories: ['Energia: BLOCKED'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Categorias'), findsOneWidget);
      expect(find.textContaining('Energia'), findsOneWidget);
    });

    testWidgets('5 issues section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(
                enabled: true,
                readinessPercent: 20,
                readinessLabel: 'BLOCKED',
                summary: 'ok',
                issues: ['Energia não confirmada: falta potência'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Problemas'), findsOneWidget);
      expect(find.textContaining('Energia'), findsOneWidget);
    });

    testWidgets('6 recommendations section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(
                enabled: true,
                readinessPercent: 30,
                readinessLabel: 'BLOCKED',
                summary: 'ok',
                recommendations: ['1. Confirmar energia.'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Recomendações'), findsOneWidget);
      expect(find.textContaining('Confirmar energia'), findsOneWidget);
    });

    testWidgets('7 capability disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayPreparationPanel(
              model: PlayPreparationViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canEventPreparation'), findsOneWidget);
    });

    testWidgets('8 empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.textContaining('Meu evento está pronto?'), findsNothing);
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
    });

    testWidgets('9 pipeline reply', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Meu evento está pronto?');
      await tester.pumpAndSettle();
      // FASE CONVERSACIONAL — a prontidão chega à conversa sem o nome do
      // módulo ("Preparation — prontidão: …").
      expectReplyHasSubstance(c.messages.last.text, reason: 'preparation');
      c.dispose();
    });

    testWidgets('10 panel after send', (tester) async {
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
      await c.send('Falta alguma coisa?');
      await tester.pumpAndSettle();
      expect(c.preparation, isNotNull);
      expect(find.textContaining('Preparação'), findsWidgets);
      c.dispose();
    });

    testWidgets('11 montagem question', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Posso iniciar a montagem? evento: Alpha; energia pendente');
      await tester.pumpAndSettle();
      expect(c.preparation!.issues, isNotEmpty);
      c.dispose();
    });

    testWidgets('12 bloqueio dual path', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Existe algum bloqueio? energia pendente');
      await tester.pumpAndSettle();
      expect(c.preparation, isNotNull);
      expect(c.lifecycle, isNotNull);
      c.dispose();
    });

    testWidgets('13 no overflow medium', (tester) async {
      tester.view.physicalSize = const Size(900, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 1000,
              child: PlayWorkspacePanel(capabilities: caps, controller: c),
            ),
          ),
        ),
      );
      await c.send('Meu evento está pronto?');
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
      await c.send('Meu evento está pronto?');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    });

    testWidgets('15 observability counters', (tester) async {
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
      await c.send('Meu evento está pronto? energia pendente');
      await tester.pumpAndSettle();
      final last = obs.records.last;
      expect(last.preparationOpened, greaterThan(0));
      expect(last.readinessViewed, greaterThan(0));
      expect(last.toDeterministicMap()['recommendationsViewed'], isNotNull);
      c.dispose();
    });

    testWidgets('scenario ready event', (tester) async {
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
      await c.send(
        'Meu evento está pronto? evento: Alpha; local confirmado; '
        'energia confirmada; equipe completa; equipamentos ok; cronograma ok; '
        'cliente ok; documentacao ok; logistica ok; briefing ok',
      );
      await tester.pumpAndSettle();
      expect(c.preparation!.readinessPercent!, greaterThanOrEqualTo(85));
      expect(c.preparation!.readinessLabel, 'READY');
      c.dispose();
    });

    testWidgets('scenario partial event', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Falta alguma coisa? evento: Beta; local confirmado; '
        'energia confirmada; equipamento pendente; cronograma apertado',
      );
      await tester.pumpAndSettle();
      expect(c.preparation!.readinessPercent!, lessThan(85));
      expect(c.preparation!.issues, isNotEmpty);
      c.dispose();
    });

    testWidgets('scenario blocked event', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Posso iniciar a montagem? evento: Gamma; energia pendente; '
        'equipe incompleta; local pendente; documentacao ausente',
      );
      await tester.pumpAndSettle();
      expect(c.preparation!.readinessLabel, 'BLOCKED');
      expect(c.preparation!.recommendations, isNotEmpty);
      expectConversationalReply(c.messages.last.text);
      c.dispose();
    });
  });
}
