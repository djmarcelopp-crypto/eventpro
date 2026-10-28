import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'play_reply_expectations.dart';

void main() {
  group('FEATURE-009 Event Brain widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();

    testWidgets('1 empty panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(enabled: true, empty: true),
            ),
          ),
        ),
      );
      expect(find.textContaining('Executive'), findsOneWidget);
    });

    testWidgets('2 summary section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(
                enabled: true,
                summary: 'Existem 5 eventos ativos.',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Resumo Executivo'), findsOneWidget);
      expect(find.textContaining('5 eventos'), findsOneWidget);
    });

    testWidgets('3 priorities section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(
                enabled: true,
                summary: 'ok',
                priorities: ['CRITICAL · Energia (Daily): pendente'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Prioridades'), findsOneWidget);
      expect(find.textContaining('CRITICAL'), findsOneWidget);
    });

    testWidgets('4 risks section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(
                enabled: true,
                summary: 'ok',
                risks: ['Energia: Risco de energia'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Riscos'), findsOneWidget);
    });

    testWidgets('5 conflicts section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(
                enabled: true,
                summary: 'ok',
                conflicts: ['Lifecycle READY vs Preparation BLOCKED'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Conflitos'), findsOneWidget);
    });

    testWidgets('6 opportunities section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(
                enabled: true,
                summary: 'ok',
                opportunities: ['Cliente aguardando retorno'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Oportunidades'), findsOneWidget);
    });

    testWidgets('7 recommendations section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(
                enabled: true,
                summary: 'ok',
                recommendations: ['1. Tratar: Confirmar energia.'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Recomendações'), findsOneWidget);
    });

    testWidgets('8 capability disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayEventBrainPanel(
              model: PlayEventBrainViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canEventBrain'), findsOneWidget);
    });

    testWidgets('9 empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.textContaining('Qual é a situação geral?'), findsNothing);
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
    });

    testWidgets('10 pipeline reply', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Qual é a situação geral?');
      await tester.pumpAndSettle();
      // FASE CONVERSACIONAL — a leitura geral chega à conversa sem o nome do
      // módulo ("Event Brain — resumo: …").
      expectReplyHasSubstance(c.messages.last.text, reason: 'event brain');
      c.dispose();
    });

    testWidgets('11 panel after send', (tester) async {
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
      await c.send('O que mais preocupa hoje?');
      await tester.pumpAndSettle();
      expect(c.brain, isNotNull);
      expect(find.textContaining('Executive'), findsWidgets);
      c.dispose();
    });

    testWidgets('12 inconsistencia question', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Existe alguma inconsistência? lifecycle diz ready '
        'preparation diz blocked',
      );
      await tester.pumpAndSettle();
      expect(c.brain!.conflicts, isNotEmpty);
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
      await c.send('Qual decisão devo tomar agora?');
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
      await c.send('Qual é a situação geral?');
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
      await c.send('O que mais preocupa hoje? energia pendente');
      await tester.pumpAndSettle();
      final last = obs.records.last;
      expect(last.executiveOpened, greaterThan(0));
      expect(last.summaryViewed, greaterThan(0));
      expect(last.toDeterministicMap()['executiveOpened'], isNotNull);
      c.dispose();
    });

    testWidgets('scenario healthy operation', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Qual é a situação geral? eventos ativos: 3; pronto para montagem',
      );
      await tester.pumpAndSettle();
      expect(c.brain!.summary, isNotNull);
      expectConversationalReply(c.messages.last.text);
      c.dispose();
    });

    testWidgets('scenario with conflicts', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Existe alguma inconsistência? lifecycle diz ready '
        'preparation diz blocked; proposta pronta; contrato inexistente',
      );
      await tester.pumpAndSettle();
      expect(c.brain!.conflicts.length, greaterThanOrEqualTo(1));
      c.dispose();
    });

    testWidgets('scenario critical operation', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'O que mais preocupa hoje? eventos ativos: 5; evento: Alpha; '
        'energia pendente; risco crítico; infraestrutura elétrica',
      );
      await tester.pumpAndSettle();
      expect(
        c.brain!.priorities.any((p) => p.contains('CRITICAL')) ||
            c.brain!.risks.any((r) => r.toLowerCase().contains('energia')),
        isTrue,
      );
      expect(c.brain!.recommendations, isNotEmpty);
      c.dispose();
    });
  });
}
