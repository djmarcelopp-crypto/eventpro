import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/navigation/app_shell_destination.dart';
import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'play_reply_expectations.dart';

void main() {
  group('FEATURE-003 PLAY widgets', () {
    final now = DateTime.utc(2026, 7, 23, 3);
    DateTime clock() => now;

    final caps = AssistantCapabilities.localPlayUi();

    testWidgets('1 empty state visible', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.textContaining(
        'Posso consultar sua agenda, clientes',
      ), findsOneWidget);
    });

    testWidgets('2 message field present', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('3 send by button', (tester) async {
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
      await tester.enterText(
        find.byType(TextField),
        'Consultar estado operacional',
      );
      await tester.tap(find.byIcon(Icons.send));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(controller.messages, isNotEmpty);
      controller.dispose();
    });

    testWidgets('4 user message bubble', (tester) async {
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
      await controller.send('Consultar estado operacional');
      await tester.pumpAndSettle();
      expect(find.text('Consultar estado operacional'), findsWidgets);
      controller.dispose();
    });

    testWidgets('5 PLAY reply rendered', (tester) async {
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
      await controller.send('Mostre a situação comercial do evento.');
      await tester.pumpAndSettle();
      // FASE CONVERSACIONAL — a resposta continua sendo renderizada, mas sem o
      // relatório interno: nada de "Interpretei como…", de flags de capability
      // nem do aviso robótico "Nenhuma ação automática foi executada".
      expect(controller.messages.last.text.trim(), isNotEmpty);
      expectConversationalReply(controller.messages.last.text);
      controller.dispose();
    });

    testWidgets('6 loading indicator while sending', (tester) async {
      final controller = PlayConversationController(
        capabilities: caps,
        pipeline: _SlowPipeline(caps),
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
      final future = controller.send('Consultar estado operacional');
      await tester.pump();
      expect(find.textContaining('processando'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      await tester.pump(const Duration(milliseconds: 30));
      await future;
      await tester.pumpAndSettle();
      controller.dispose();
    });

    testWidgets('7 error view', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: PlayErrorView(message: 'falhou')),
        ),
      );
      expect(find.text('falhou'), findsOneWidget);
    });

    testWidgets('8 operational panel', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayOperationalOverview(
              model: const PlayOperationalStateViewModel(
                enabled: true,
                overallStatus: 'HEALTHY',
                workflowHealth: 'HEALTHY',
                sessionHealth: 'HEALTHY',
                riskLevel: 'HEALTHY',
                pendingActions: 0,
                criticalItems: 0,
                nextSuggestedStep: 'Continuar',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Operational Intelligence'), findsOneWidget);
    });

    testWidgets('9 commercial panel', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayCommercialPanel(
              model: const PlayCommercialSummaryViewModel(
                enabled: true,
                overallSituation: 'Estável',
                client: 'Acme',
                event: 'Gala',
                pending: 1,
                risks: 0,
                opportunities: 1,
                nextAction: 'Ligar',
                nextContact: 'Acme',
                opportunityLevel: 'MEDIUM',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Commercial Copilot'), findsOneWidget);
      expect(find.textContaining('Acme'), findsWidgets);
    });

    testWidgets('10 recommendations card', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayRecommendationCard(
              model: const PlayRecommendationViewModel(
                title: 'Seguir plano',
                typeLabel: 'NEXT_STEP',
                priorityLabel: 'HIGH',
                reason: 'workflow',
                confidenceLabel: 'Alta confiança',
                statusLabel: 'PENDENTE',
              ),
            ),
          ),
        ),
      );
      expect(find.text('Seguir plano'), findsOneWidget);
    });

    testWidgets('11 insights card', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayInsightCard(
              model: const PlayInsightViewModel(
                title: 'Workflow consistente.',
                typeLabel: 'CONSISTENCY',
                severityLabel: 'INFO',
                description: 'ok',
                sourcesLabel: 'WORKFLOW',
                confidenceLabel: 'Alta confiança',
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Workflow consistente'), findsOneWidget);
    });

    testWidgets('12 multimodal card shows limitation copy', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayMultimodalAnalysisCard(
              model: const PlayMultimodalSummaryViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('não interpreta mídia real'), findsOneWidget);
    });

    testWidgets('13 capability disabled guard', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayOperationalOverview(
              model: const PlayOperationalStateViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.textContaining('canOperationalIntelligence'), findsOneWidget);
    });

    testWidgets('14 no overflow at medium width', (tester) async {
      tester.view.physicalSize = const Size(900, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 800,
              child: PlayWorkspacePanel(capabilities: caps),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('15 no overflow at minimum width', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 800,
              child: PlayWorkspacePanel(capabilities: caps),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('integration commercial path', (tester) async {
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
      await controller.send('Mostre a situação comercial do evento.');
      await tester.pumpAndSettle();
      // FASE CONVERSACIONAL — a conversa continua dizendo, em linguagem humana,
      // que nada foi alterado: a garantia é verificada pelo conteúdo real da
      // resposta, não mais pelo aviso robótico fixo.
      expect(
        controller.messages.last.text.toLowerCase(),
        isNot(contains('erp alterado')),
      );
      expectConversationalReply(controller.messages.last.text);
      controller.dispose();
    });

    testWidgets('integration multimodal textual path', (tester) async {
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
      await controller.send(
        'Analise esta descrição de foto: acesso estreito e sem medidas do palco.',
      );
      await tester.pumpAndSettle();
      expect(
        controller.messages.last.text.contains('mídia real') ||
            controller.multimodal != null,
        isTrue,
      );
      // FASE CONVERSACIONAL — a leitura do material chega legível: sem códigos
      // de status, sem prefixo de módulo e sem o aviso interno de sempre.
      expectConversationalReply(controller.messages.last.text);
      expect(controller.messages.last.text, isNot(contains('NEEDS_')));
      controller.dispose();
    });

    testWidgets('RC-UX-MULTIMODAL: no technical media dropdown', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: caps)),
        ),
      );
      expect(find.text('Entrada multimodal textual'), findsNothing);
      expect(find.text('IMAGE'), findsNothing);
      expect(find.text('PHOTO'), findsNothing);
      expect(find.text('AUDIO'), findsNothing);
      expect(find.text('TRANSCRIPT'), findsNothing);
      expect(find.text('TEXT_ATTACHMENT'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString().startsWith('DropdownButton'),
        ),
        findsNothing,
      );
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('RC-UX-MULTIMODAL: photo/voice CTAs gated by capabilities', (
      tester,
    ) async {
      final off = AssistantCapabilities.localPlayUi().copyWith(
        canPlayLocalPhotoAttach: false,
        canPlayLocalSpeechInput: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: off)),
        ),
      );
      expect(find.byTooltip('Anexar foto'), findsNothing);
      expect(find.byTooltip('Falar com o DJ PRO AI'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);

      final on = AssistantCapabilities.localPlayUi().copyWith(
        canPlayLocalPhotoAttach: true,
        canPlayLocalSpeechInput: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PlayWorkspacePanel(capabilities: on)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Anexar foto'), findsOneWidget);
      // Voice CTA also needs a supported speech port; without port it stays hidden.
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('PlayPage renders DJ PRO AI title and subtitle', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: PlayPage()));
      expect(find.text('DJ PRO AI'), findsWidgets);
      expect(find.text('Inteligência integrada à OPPER PRO'), findsWidgets);
      expect(find.byType(PlayWorkspacePanel), findsOneWidget);
    });

    test('official route is /assistant', () {
      expect(AppRoutes.assistant, '/assistant');
    });

    test('DJ PRO AI destination is present in appShellDestinations', () {
      expect(appShellDestinations.any((d) => d.label == 'DJ PRO AI'), isTrue);
      final play = appShellDestinations.firstWhere(
        (d) => d.label == 'DJ PRO AI',
      );
      expect(play.route, AppRoutes.assistant);
      expect(play.matchPrefixes, contains(AppRoutes.assistant));
    });

    test('appShellSelectedIndex(/assistant) selects DJ PRO AI', () {
      final playIndex = appShellDestinations.indexWhere(
        (d) => d.label == 'DJ PRO AI',
      );
      expect(playIndex, greaterThanOrEqualTo(0));
      expect(appShellSelectedIndex(AppRoutes.assistant), playIndex);
      expect(appShellSelectedIndex('/assistant'), playIndex);
    });

    testWidgets('workspace opens via public PlayPage', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: PlayPage()));
      expect(find.byType(PlayWorkspacePanel), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.textContaining(
        'Posso consultar sua agenda, clientes',
      ), findsOneWidget);
    });

    testWidgets('PlayPage no overflow desktop width', (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        const MaterialApp(
          home: SizedBox(width: 1200, height: 900, child: PlayPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('PlayPage no overflow narrow width', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        const MaterialApp(
          home: SizedBox(width: 390, height: 800, child: PlayPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('GoRoute /assistant hosts PlayPage', (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.assistant,
        routes: [
          GoRoute(
            path: AppRoutes.assistant,
            builder: (context, state) => const PlayPage(),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      expect(find.byType(PlayPage), findsOneWidget);
      expect(find.text('DJ PRO AI'), findsWidgets);
      expect(find.byType(PlayWorkspacePanel), findsOneWidget);
    });

    testWidgets('quick access cards navigate to the four modules', (
      tester,
    ) async {
      final destinations = <String, String>{
        'AGENDA': AppRoutes.agenda,
        'ORÇAMENTOS': AppRoutes.quotes,
        'OPERAÇÃO': AppRoutes.operationsLots,
        'ANÁLISE': AppRoutes.dashboard,
      };
      final router = GoRouter(
        initialLocation: AppRoutes.assistant,
        routes: [
          GoRoute(
            path: AppRoutes.assistant,
            builder: (context, state) => const PlayPage(),
          ),
          for (final entry in destinations.entries)
            GoRoute(
              path: entry.value,
              builder: (context, state) =>
                  Scaffold(body: Center(child: Text('DESTINO:${entry.key}'))),
            ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      for (final entry in destinations.entries) {
        final label = entry.key;
        final route = entry.value;
        await tester.tap(
          find.descendant(
            of: find.byType(PlayWorkspacePanel),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        final current = router.routerDelegate.currentConfiguration.uri.path;
        expect(current, route, reason: 'card $label deve navegar');
        expect(find.text('DESTINO:$label'), findsOneWidget);
        router.go(AppRoutes.assistant);
        await tester.pumpAndSettle();
      }
    });
  });
}

class _SlowPipeline extends PlayLocalPipeline {
  _SlowPipeline(AssistantCapabilities capabilities)
    : super(capabilities: capabilities);

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.process(
      rawText,
      playMessageId: playMessageId,
      userMessageId: userMessageId,
      followUpAnchor: followUpAnchor,
      originState: originState,
    );
  }
}
