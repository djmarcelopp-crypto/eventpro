import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'play_reply_expectations.dart';

void main() {
  group('FEATURE-005 Lifecycle widgets', () {
    final now = DateTime.utc(2026, 7, 23, 17);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();

    testWidgets('1 empty lifecycle panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(enabled: true, empty: true),
            ),
          ),
        ),
      );
      expect(find.textContaining('Lifecycle'), findsOneWidget);
    });

    testWidgets('2 current phase', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                currentPhase: 'Planejamento',
                healthLabel: 'GOOD',
                overallProgress: 68,
                headline: 'ok',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Planejamento'), findsWidgets);
    });

    testWidgets('3 progress bar labels', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                overallProgress: 68,
                planningPercent: 68,
                checklistPercent: 70,
                commercialPercent: 90,
                operationalPercent: 80,
                proposalPercent: 100,
                headline: 'ok',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Planning 68%'), findsOneWidget);
      expect(find.textContaining('Proposal 100%'), findsOneWidget);
    });

    testWidgets('4 timeline vertical items', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                headline: 'ok',
                timeline: [
                  '● Lead (IN_PROGRESS)',
                  '○ Descoberta (NOT_STARTED)',
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('● Lead'), findsOneWidget);
    });

    testWidgets('5 health panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                healthLabel: 'WARNING',
                overallProgress: 40,
                headline: 'atenção',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Health: WARNING'), findsOneWidget);
    });

    testWidgets('6 blockers list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                headline: 'ok',
                blockers: ['Energia desconhecida: potência ausente'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Energia desconhecida'), findsOneWidget);
    });

    testWidgets('7 dependencies list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                headline: 'ok',
                dependencies: ['Energia → Local: Energia depende do local.'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Energia depende do local'), findsOneWidget);
    });

    testWidgets('8 milestones list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                headline: 'ok',
                milestones: ['COMPLETED · Lead criado'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Lead criado'), findsOneWidget);
    });

    testWidgets('9 next action', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(
                enabled: true,
                headline: 'ok',
                nextAction: 'Confirmar potência elétrica antes da montagem.',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('potência elétrica'), findsOneWidget);
    });

    testWidgets('10 capability disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayLifecyclePanel(
              model: PlayLifecycleSummaryViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canEventLifecycle'), findsOneWidget);
    });

    testWidgets('11 empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.textContaining('Como está meu evento?'), findsNothing);
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
    });

    testWidgets('12 pipeline reply mentions lifecycle', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Como está meu evento?');
      await tester.pumpAndSettle();
      // FASE CONVERSACIONAL — o assunto chega à conversa sem o nome interno do
      // módulo ("Lifecycle — fase: …").
      expectReplyHasSubstance(c.messages.last.text, reason: 'lifecycle');
      c.dispose();
    });

    testWidgets('13 lifecycle panel after send', (tester) async {
      // FASE CONVERSACIONAL — o painel é verificado pelo widget, não pelo nome
      // do módulo dentro da resposta. Layout largo para o painel ser montado
      // ao lado da conversa (em largura média ele fica na aba "Painéis").
      tester.view.physicalSize = const Size(1100, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Existe algum bloqueio?');
      await tester.pumpAndSettle();
      expect(c.lifecycle, isNotNull);
      expect(find.byType(PlayLifecyclePanel), findsOneWidget);
      c.dispose();
    });

    testWidgets('14 no overflow medium', (tester) async {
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
      await c.send('Qual o próximo passo?');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    });

    testWidgets('15 no overflow narrow', (tester) async {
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
      await c.send('Como está meu evento?');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    });

    testWidgets('scenario starting event', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('Como está meu evento? cliente: Acme; evento: Kickoff');
      await tester.pumpAndSettle();
      expect(c.lifecycle!.blockers, isNotEmpty);
      expect(c.lifecycle!.overallProgress! < 70, isTrue);
      c.dispose();
    });

    testWidgets('scenario planning event', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Como está meu evento? fase: PLANNING; cliente: Acme; '
        'evento: Gala; local: Centro; data: 2026-09-01; horário: 19:00; '
        'responsável: Maria',
      );
      await tester.pumpAndSettle();
      expect(c.lifecycle!.currentPhase, contains('Planejamento'));
      c.dispose();
    });

    testWidgets('scenario near execution', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Estamos atrasados? fase: SETUP; cliente: Acme; evento: Gala; '
        'local: Centro; data: 2026-09-01; horário: 19:00; energia: 63A; '
        'equipe: 4; equipamentos: PA; montagem: 08:00; responsável: Maria',
      );
      await tester.pumpAndSettle();
      expect(
        c.lifecycle!.currentPhase == 'Montagem' ||
            c.lifecycle!.nextAction != null,
        isTrue,
      );
      expectConversationalReply(c.messages.last.text);
      c.dispose();
    });
  });
}
