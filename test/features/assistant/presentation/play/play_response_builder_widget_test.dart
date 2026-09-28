import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-014 PLAY Response Builder widgets', () {
    final now = DateTime.utc(2026, 7, 23, 21);
    DateTime clock() => now;
    final caps = AssistantCapabilities.localPlayUi();
    final debugCaps = AssistantCapabilities.localPlayUi(demoFriendly: true);

    testWidgets('1 empty debug panel', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayResponseBuilderDebugPanel(
              model: PlayResponseBuilderDebugViewModel(
                enabled: true,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(
        find.textContaining('PLAY Response Builder Debug'),
        findsOneWidget,
      );
      expect(find.textContaining('Nenhuma composição'), findsOneWidget);
    });

    testWidgets('2 sections and status', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayResponseBuilderDebugPanel(
              model: PlayResponseBuilderDebugViewModel(
                enabled: true,
                statusLabel: 'COMPOSED',
                blueprintId: 'prb|demo',
                sectionLabels: ['Resumo', 'Destaques'],
                itemLines: ['Resumo · Evento Alpha'],
                sectionCount: 2,
                itemCount: 1,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('COMPOSED'), findsWidgets);
      expect(find.textContaining('prb|demo'), findsOneWidget);
      expect(find.textContaining('Resumo'), findsWidgets);
    });

    testWidgets('3 limitations section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayResponseBuilderDebugPanel(
              model: PlayResponseBuilderDebugViewModel(
                enabled: true,
                statusLabel: 'INSUFFICIENT_CONTEXT',
                limitationCodes: ['insufficient_context'],
                itemLines: ['Limitações · contexto insuficiente'],
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Limitações'), findsWidgets);
      expect(find.textContaining('insufficient_context'), findsOneWidget);
    });

    testWidgets('4 items list', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayResponseBuilderDebugPanel(
              model: PlayResponseBuilderDebugViewModel(
                enabled: true,
                statusLabel: 'COMPOSED',
                itemLines: ['Resumo · Alpha', 'Destaques · Risco energia'],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Itens'), findsOneWidget);
      expect(find.textContaining('Risco energia'), findsOneWidget);
    });

    testWidgets('5 disabled model hides via guard', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayResponseBuilderDebugPanel(
              model: PlayResponseBuilderDebugViewModel(
                enabled: false,
                empty: true,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('PLAY Response Builder Debug'), findsNothing);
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
      await tester.pumpAndSettle();
      expect(find.textContaining('PLAY Response Builder Debug'), findsNothing);
    });

    testWidgets('7 debug visible with demoFriendly', (tester) async {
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
      await c.send('Resumir situação do evento');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('PLAY Response Builder Debug'),
        findsOneWidget,
      );
    });

    testWidgets('8 controller stores playResponseBuilder after send', (
      tester,
    ) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await c.send('Resumir situação do evento');
      expect(c.playResponseBuilder, isNotNull);
      // Debug cap off → sanitized empty debug payload (metrics via pipeline).
      expect(c.playResponseBuilder!.enabled, isFalse);
      expect(c.playResponseBuilder!.blueprintId, isNull);
      expect(c.playResponseBuilder!.itemLines, isEmpty);
    });

    testWidgets('9 ui observability records composition counters', (
      tester,
    ) async {
      final observer = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: caps,
        clock: clock,
        observer: observer,
      );
      await c.send(
        'Consulta múltipla do evento; energia pendente; equipe pendente',
      );
      expect(observer.records, isNotEmpty);
      expect(observer.records.last.responsesComposed, greaterThanOrEqualTo(0));
    });

    testWidgets('10 clearConversation resets playResponseBuilder', (
      tester,
    ) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await c.send('Resumir situação do evento');
      expect(c.playResponseBuilder, isNotNull);
      c.clearConversation();
      expect(c.playResponseBuilder, isNull);
    });

    testWidgets('11 reply has no automatic actions claim when composed', (
      tester,
    ) async {
      final c = PlayConversationController(capabilities: caps, clock: clock);
      await c.send(
        'Consulta múltipla do evento; energia pendente; equipe pendente; '
        'cliente aguardando; Eventos hoje: Alpha',
      );
      final playMsgs = c.messages.where((m) => m.role == PlayMessageRole.play);
      expect(playMsgs, isNotEmpty);
      // FASE CONVERSACIONAL — a resposta não anuncia ação automática: nem pelo
      // aviso antigo, nem pelo relatório interno de interpretação.
      final last = playMsgs.last.text.toLowerCase();
      expect(last, isNot(contains('interpretei como')));
      expect(last, isNot(contains('nenhuma ação automática')));
      expect(last, isNot(contains('erp alterado')));
    });

    testWidgets('12 cap off keeps legacy reply without PRB sections header', (
      tester,
    ) async {
      final offCaps = AssistantCapabilities.localPlayUi().copyWith(
        canPlayResponseBuilder: false,
      );
      final c = PlayConversationController(capabilities: offCaps, clock: clock);
      await c.send('Consulta estado operacional');
      expect(c.playResponseBuilder?.enabled, isFalse);
      expect(c.messages.last.text.contains('Limitações de contexto'), isFalse);
    });
  });
}
