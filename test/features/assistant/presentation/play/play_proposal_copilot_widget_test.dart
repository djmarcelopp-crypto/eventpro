import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'play_reply_expectations.dart';

void main() {
  group('FEATURE-004 Proposal Copilot widgets', () {
    final now = DateTime.utc(2026, 7, 23, 14);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();

    const incompleteText =
        'Falta alguma informação para a proposta? cliente: Acme';
    const completeText =
        'Posso enviar a proposta? '
        'cliente: Acme; evento: Gala VIP; local: Centro; data: 2026-08-10; '
        'horário: 20:00; energia: 63A; montagem: 08:00-18:00; '
        'equipamentos: PA+LED; equipe: 4 técnicos; convidados: 300; '
        'responsável: Maria; estrutura: palco; notes: led vip';

    testWidgets('1 empty proposal panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(enabled: true, empty: true),
            ),
          ),
        ),
      );
      expect(find.textContaining('Proposal Copilot'), findsOneWidget);
    });

    testWidgets('2 readiness badge', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                readinessScore: 82,
                stageLabel: 'READY_FOR_PROPOSAL',
                headline: 'ok',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Readiness 82'), findsOneWidget);
    });

    testWidgets('3 checklist rows', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                readinessScore: 50,
                checklist: ['CONFIRMED · Local confirmado'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Local confirmado'), findsOneWidget);
    });

    testWidgets('4 pending list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                pending: ['Cliente não informou horário.'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('horário'), findsOneWidget);
    });

    testWidgets('5 risks list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                risks: ['Energia insuficiente: potência ausente'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Energia'), findsOneWidget);
    });

    testWidgets('6 opportunities list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                opportunities: ['Painel de LED: contexto VIP'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('LED'), findsOneWidget);
    });

    testWidgets('7 suggestions list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                suggestions: ['Qual a potência disponível?'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('potência'), findsOneWidget);
    });

    testWidgets('8 capability disabled guard', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canProposalCopilot'), findsOneWidget);
    });

    testWidgets('9 summary headline', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                headline: 'Há pendências que impedem uma proposta completa.',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('pendências'), findsOneWidget);
    });

    testWidgets('10 stage label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayProposalPanel(
              model: PlayProposalSummaryViewModel(
                enabled: true,
                stageLabel: 'DISCOVERY',
                headline: 'x',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('DISCOVERY'), findsOneWidget);
    });

    testWidgets('11 empty state sem sugestões', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(
        find.textContaining('Falta alguma informação para a proposta?'),
        findsNothing,
      );
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
    });

    testWidgets('12 pipeline reply mentions proposal', (tester) async {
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
      await controller.send(incompleteText);
      await tester.pumpAndSettle();
      expectReplyHasSubstance(controller.messages.last.text, reason: 'proposta');
      controller.dispose();
    });

    testWidgets('13 proposal panel after send', (tester) async {
      // FASE CONVERSACIONAL — o painel é verificado pelo widget, não pelo nome
      // do módulo dentro da resposta. Layout largo para o painel ser montado
      // ao lado da conversa (em largura média ele fica na aba "Painéis").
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
            body: PlayWorkspacePanel(
              capabilities: caps,
              controller: controller,
            ),
          ),
        ),
      );
      await controller.send(incompleteText);
      await tester.pumpAndSettle();
      expect(controller.proposal, isNotNull);
      expect(find.byType(PlayProposalPanel), findsOneWidget);
      controller.dispose();
    });

    testWidgets('14 no overflow medium width with proposal', (tester) async {
      tester.view.physicalSize = const Size(900, 900);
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
              width: 900,
              height: 900,
              child: PlayWorkspacePanel(
                capabilities: caps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await controller.send(incompleteText);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      controller.dispose();
    });

    testWidgets('15 no overflow minimum width with proposal', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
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
              width: 400,
              height: 900,
              child: PlayWorkspacePanel(
                capabilities: caps,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await controller.send(incompleteText);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      controller.dispose();
    });

    testWidgets('scenario A incomplete → pending + low readiness + questions', (
      tester,
    ) async {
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
      await controller.send(incompleteText);
      await tester.pumpAndSettle();
      final p = controller.proposal!;
      expect(p.pending, isNotEmpty);
      expect(p.readinessScore! < 40, isTrue);
      expect(p.suggestions, isNotEmpty);
      expect(p.readyForProposal, isFalse);
      expect(
        controller.messages.last.text.toLowerCase(),
        isNot(contains('orçamento criado')),
      );
      controller.dispose();
    });

    testWidgets('scenario B complete → checklist + high readiness + ready', (
      tester,
    ) async {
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
      await controller.send(completeText);
      await tester.pumpAndSettle();
      final p = controller.proposal!;
      expect(
        p.checklist.where((c) => c.startsWith('CONFIRMED')).length,
        greaterThanOrEqualTo(6),
      );
      expect(p.readinessScore! >= 75, isTrue);
      expect(p.readyForProposal, isTrue);
      // FASE CONVERSACIONAL — a resposta diz, em linguagem humana, que dá para
      // montar a proposta (e que nada foi enviado automaticamente).
      expectReplyHasSubstance(controller.messages.last.text, reason: 'proposta pronta');
      controller.dispose();
    });
  });
}
