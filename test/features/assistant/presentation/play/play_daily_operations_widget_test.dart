import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'play_reply_expectations.dart';

void main() {
  group('FEATURE-006 Daily Operations widgets', () {
    final now = DateTime.utc(2026, 7, 23, 19);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();

    testWidgets('1 empty panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(enabled: true, empty: true),
            ),
          ),
        ),
      );
      expect(find.textContaining('Hoje'), findsOneWidget);
    });

    testWidgets('2 executive summary', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(
                enabled: true,
                dateLabel: '2026-07-23',
                executiveSummary: 'Hoje existem 4 eventos ativos.',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('4 eventos'), findsOneWidget);
    });

    testWidgets('3 priorities section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(
                enabled: true,
                executiveSummary: 'ok',
                priorities: ['CRITICAL · Energia pendente: falta potência'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('CRITICAL'), findsOneWidget);
    });

    testWidgets('4 events section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(
                enabled: true,
                executiveSummary: 'ok',
                eventsToday: ['Alpha', 'Beta (atenção)'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Alpha'), findsOneWidget);
    });

    testWidgets('5 alerts section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(
                enabled: true,
                executiveSummary: 'ok',
                alerts: ['Evento sem equipe: contexto'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('sem equipe'), findsOneWidget);
    });

    testWidgets('6 next steps', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(
                enabled: true,
                executiveSummary: 'ok',
                nextSteps: ['Confirmar a energia do Evento Alpha.'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Confirmar a energia'), findsOneWidget);
    });

    testWidgets('7 capability disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canDailyOperations'), findsOneWidget);
    });

    testWidgets('8 date badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayDailyOperationsPanel(
              model: PlayDailyOperationsViewModel(
                enabled: true,
                dateLabel: '2026-07-23',
                executiveSummary: 'ok',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('2026-07-23'), findsOneWidget);
    });

    testWidgets('9 empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.textContaining('Como está meu dia?'), findsNothing);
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
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      // FASE CONVERSACIONAL — o dia chega à conversa sem o nome do módulo
      // ("Daily Operations — resumo: …").
      expectReplyHasSubstance(c.messages.last.text, reason: 'daily');
      c.dispose();
    });

    testWidgets('11 panel after send', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send('O que precisa da minha atenção?');
      await tester.pumpAndSettle();
      expect(c.daily, isNotNull);
      expect(find.textContaining('Hoje'), findsWidgets);
      c.dispose();
    });

    testWidgets('12 priority question', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Qual evento é prioridade? evento: Alpha; energia pendente; risco crítico',
      );
      await tester.pumpAndSettle();
      expect(c.daily!.priorities, isNotEmpty);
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
      await c.send('Como está meu dia?');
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
      await c.send('Como está meu dia?');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      c.dispose();
    });

    testWidgets('15 resumo do dia — empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      // A parede de sugestões foi removida; o campo é o convite principal.
      expect(find.textContaining('Qual evento é prioridade?'), findsNothing);
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
    });

    testWidgets('scenario quiet day', (tester) async {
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
      expect(
        c.daily!.executiveSummary!.toLowerCase(),
        contains('não há eventos'),
      );
      c.dispose();
    });

    testWidgets('scenario multiple events', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'Como está meu dia? eventos hoje: Alpha; Beta; Gamma; Delta',
      );
      await tester.pumpAndSettle();
      expect(c.daily!.eventsToday.length, greaterThanOrEqualTo(3));
      c.dispose();
    });

    testWidgets('scenario critical risk', (tester) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayWorkspacePanel(capabilities: caps, controller: c),
          ),
        ),
      );
      await c.send(
        'O que precisa da minha atenção? evento: Evento Alpha; '
        'energia pendente; risco crítico',
      );
      await tester.pumpAndSettle();
      expect(
        c.daily!.priorities.any((p) => p.contains('CRITICAL')) ||
            c.daily!.risks.isNotEmpty ||
            c.daily!.alerts.any(
              (a) =>
                  a.toLowerCase().contains('crítico') ||
                  a.toLowerCase().contains('critico') ||
                  a.toLowerCase().contains('energia'),
            ),
        isTrue,
      );
      expectConversationalReply(c.messages.last.text);
      c.dispose();
    });
  });
}
