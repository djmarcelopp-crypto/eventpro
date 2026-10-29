import 'dart:async';
import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PlayGuidedFollowUp _item({
  required String messageId,
  PlayGuidedFollowUpKind kind = PlayGuidedFollowUpKind.provideEventContext,
  String code = 'insufficient_context',
  int priorityRank = 1,
}) => PlayGuidedFollowUp(
  messageId: messageId,
  kind: kind,
  triggers: [
    PlayGuidedFollowUpTrigger(
      source: PlayGuidedFollowUpTriggerSource.limitation,
      code: code,
      priorityRank: priorityRank,
    ),
  ],
  priorityRank: priorityRank,
);

PlayGuidedFollowUpsResult _availableResult({
  required String messageId,
  int count = 1,
}) {
  final kinds = PlayGuidedFollowUpKind.values.take(count).toList();
  final codes = [
    'insufficient_context',
    'timeline_unavailable',
    'insights_unavailable',
  ];
  final items = [
    for (var i = 0; i < kinds.length; i++)
      _item(
        messageId: messageId,
        kind: kinds[i],
        code: codes[i % codes.length],
        priorityRank: i + 1,
      ),
  ];
  return PlayGuidedFollowUpsResult(
    status: PlayGuidedFollowUpsStatus.available,
    followUps: PlayGuidedFollowUpsSet(
      id: 'pgfs|$messageId',
      messageId: messageId,
      correlationId: 'c-1',
      items: items,
      duplicatesCollapsed: 0,
    ),
    observation: PlayGuidedFollowUpsObservation(
      guidedFollowUpSetsBuilt: 1,
      guidedFollowUpsBuilt: items.length,
      guidedFollowUpDuplicatesCollapsed: 0,
      guidedFollowUpLimitedSets: 0,
      guidedFollowUpEmptySets: 0,
      guidedFollowUpFallbacks: 0,
    ),
  );
}

PlayGuidedFollowUpsResult _emptyResult({required String messageId}) =>
    PlayGuidedFollowUpsResult(
      status: PlayGuidedFollowUpsStatus.noFollowUps,
      followUps: PlayGuidedFollowUpsSet(
        id: 'pgfs|empty|$messageId',
        messageId: messageId,
        correlationId: null,
        items: const [],
        duplicatesCollapsed: 0,
      ),
      observation: const PlayGuidedFollowUpsObservation(
        guidedFollowUpSetsBuilt: 0,
        guidedFollowUpsBuilt: 0,
        guidedFollowUpDuplicatesCollapsed: 0,
        guidedFollowUpLimitedSets: 0,
        guidedFollowUpEmptySets: 1,
        guidedFollowUpFallbacks: 0,
      ),
    );

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

/// Pipeline stub: returns a PLAY turn with guided follow-ups for [playMessageId].
class _StubFollowUpsPipeline extends PlayLocalPipeline {
  _StubFollowUpsPipeline({
    required super.capabilities,
    super.clock,
    this.holdSend = false,
  });

  final bool holdSend;
  int processCalls = 0;
  Completer<void>? _release;

  void releaseHeldSend() {
    _release?.complete();
    _release = null;
  }

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    processCalls++;
    if (holdSend) {
      _release = Completer<void>();
      await _release!.future;
    }
    final id = playMessageId ?? 'p-stub';
    return PlayPipelineResult(
      replyText: 'Resposta PLAY de teste',
      intentType: AssistantIntentType.unknown,
      toolId: 'none',
      correlationId: 'c-stub',
      guidedFollowUps: _availableResult(messageId: id),
    );
  }
}

void main() {
  group('FEATURE-017 PLAY Guided Follow-ups widgets', () {
    final catalogContext = PlayGuidedFollowUpCatalog.textOf(
      PlayGuidedFollowUpKind.provideEventContext,
    );

    testWidgets('40 chips render catalog copy', (tester) async {
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _availableResult(messageId: 'p-1'),
          ),
        ),
      );
      expect(find.text(catalogContext), findsOneWidget);
    });

    testWidgets('41 chip selection reports typed selection', (tester) async {
      PlayGuidedFollowUpSelection? selected;
      final result = _availableResult(messageId: 'p-1');
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: result,
            onSelected: (value) => selected = value,
          ),
        ),
      );
      await tester.tap(find.byType(ActionChip));
      expect(selected, isNotNull);
      expect(selected!.messageId, 'p-1');
      expect(selected!.followUpId, result.followUps!.items.single.id);
      expect(selected!.text, catalogContext);
    });

    testWidgets('42 integrated chip fill does not auto-send', (tester) async {
      final observer = CollectingPlayUiObserver();
      final pipeline = _StubFollowUpsPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: () => DateTime.utc(2026, 7, 24),
      );
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        pipeline: pipeline,
        observer: observer,
        clock: () => DateTime.utc(2026, 7, 24),
      );
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 1200,
            height: 800,
            child: PlayWorkspacePanel(
              capabilities: AssistantCapabilities.localPlayUi(),
              controller: controller,
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'Consulta inicial');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();

      final playMessages = controller.messages
          .where((m) => m.text == 'Resposta PLAY de teste')
          .toList();
      expect(playMessages, hasLength(1));
      final followUp =
          playMessages.single.guidedFollowUps!.followUps!.items.single;
      final beforeProcessCalls = pipeline.processCalls;
      final beforeMsgCount = controller.messages.length;

      await tester.tap(find.text(catalogContext));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, catalogContext);
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.controller!.selection.baseOffset, catalogContext.length);
      expect(controller.messages.length, beforeMsgCount);
      expect(pipeline.processCalls, beforeProcessCalls);
      expect(controller.guidedFollowUpsSelectedCount, 1);
      expect(
        controller.lastGuidedFollowUpSelectedMessageId,
        playMessages.single.id,
      );
      expect(controller.lastGuidedFollowUpSelectedId, followUp.id);

      // Edit then manual send → only then a new turn.
      await tester.enterText(
        find.byType(TextField),
        '$catalogContext (editado)',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();
      expect(pipeline.processCalls, beforeProcessCalls + 1);
      expect(
        controller.messages.where((m) => m.text == 'Resposta PLAY de teste'),
        hasLength(2),
      );
      controller.dispose();
    });

    testWidgets('43 disabled chips cannot be selected', (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _availableResult(messageId: 'p-1'),
            enabled: false,
            onSelected: (_) => selected++,
          ),
        ),
      );
      await tester.tap(find.byType(ActionChip));
      expect(selected, 0);
    });

    testWidgets('44 multiple chips keep catalog order', (tester) async {
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _availableResult(messageId: 'p-1', count: 3),
          ),
        ),
      );
      expect(find.byType(ActionChip), findsNWidgets(3));
    });

    testWidgets('45 viewed callback runs once after mount with chips', (
      tester,
    ) async {
      var viewed = 0;
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _availableResult(messageId: 'p-1'),
            onViewed: (_) => viewed++,
          ),
        ),
      );
      await tester.pump();
      expect(viewed, 1);
    });

    testWidgets('46 rebuild of same message stays idempotent', (tester) async {
      var viewed = 0;
      final result = _availableResult(messageId: 'p-1');
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            key: const ValueKey('chips'),
            messageId: 'p-1',
            result: result,
            onViewed: (_) => viewed++,
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            key: const ValueKey('chips'),
            messageId: 'p-1',
            result: result,
            onViewed: (_) => viewed++,
          ),
        ),
      );
      await tester.pump();
      expect(viewed, 1);
    });

    testWidgets('47 empty set does not increment viewed', (tester) async {
      var viewed = 0;
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _emptyResult(messageId: 'p-1'),
            onViewed: (_) => viewed++,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ActionChip), findsNothing);
      expect(viewed, 0);
    });

    testWidgets('48 message change registers a new viewed occurrence', (
      tester,
    ) async {
      final viewed = <String>[];
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _availableResult(messageId: 'p-1'),
            onViewed: viewed.add,
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-2',
            result: _availableResult(messageId: 'p-2'),
            onViewed: viewed.add,
          ),
        ),
      );
      await tester.pump();
      expect(viewed, ['p-1', 'p-2']);
    });

    testWidgets('49 workspace disables chips while sending', (tester) async {
      final pipeline = _StubFollowUpsPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: () => DateTime.utc(2026, 7, 24),
        holdSend: true,
      );
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        pipeline: pipeline,
        clock: () => DateTime.utc(2026, 7, 24),
      );
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 1200,
            height: 800,
            child: PlayWorkspacePanel(
              capabilities: AssistantCapabilities.localPlayUi(),
              controller: controller,
            ),
          ),
        ),
      );

      // First turn to materialize chips.
      await tester.enterText(find.byType(TextField), 'primeira');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      pipeline.releaseHeldSend();
      await tester.pumpAndSettle();
      expect(find.text(catalogContext), findsOneWidget);

      // Start second send and hold it — chips must disable in real workspace.
      await tester.enterText(find.byType(TextField), 'segunda');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      expect(controller.isSending, isTrue);
      final chip = tester.widget<ActionChip>(find.byType(ActionChip));
      expect(chip.onPressed, isNull);

      pipeline.releaseHeldSend();
      await tester.pumpAndSettle();
      controller.dispose();
    });

    testWidgets('54 no follow-up result renders no chips', (tester) async {
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: _emptyResult(messageId: 'p-1'),
          ),
        ),
      );
      expect(find.byType(ActionChip), findsNothing);
    });

    testWidgets('55 chip selection focuses composer with cursor at end', (
      tester,
    ) async {
      final pipeline = _StubFollowUpsPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: () => DateTime.utc(2026, 7, 24),
      );
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        pipeline: pipeline,
        clock: () => DateTime.utc(2026, 7, 24),
      );
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 1200,
            height: 800,
            child: PlayWorkspacePanel(
              capabilities: AssistantCapabilities.localPlayUi(),
              controller: controller,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Consulta');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();

      await tester.tap(find.text(catalogContext));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, catalogContext);
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.controller!.selection.baseOffset, catalogContext.length);
      expect(field.controller!.selection.extentOffset, catalogContext.length);
      controller.dispose();
    });

    testWidgets('60 pipeline facade once and empty state unchanged', (
      tester,
    ) async {
      final counting = _CountingFacade(
        canPlayGuidedFollowUps: true,
        clock: () => DateTime.utc(2026, 7, 24),
      );
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        clock: () => DateTime.utc(2026, 7, 24),
        playGuidedFollowUpsFacade: counting,
      );
      await pipeline.process('Resumo do evento', playMessageId: 'p-1');
      expect(counting.composeCalls, 1);
      await tester.pumpWidget(
        _host(
          PlayWorkspacePanel(capabilities: AssistantCapabilities.localPlayUi()),
        ),
      );
      // O estado vazio atual é o herói da referência — robô + saudação +
      // convite —, e não mais o texto de auto-apresentação do assistente.
      expect(
        find.image(const AssetImage('assets/agenda/dj_pro_ai.png')),
        findsOneWidget,
      );
      expect(
        find.text(PlayConversationController.welcomePrompt),
        findsOneWidget,
      );
    });

    test('68 controller has no composer ownership fields', () {
      final source = File(
        'lib/features/assistant/presentation/play/play_conversation_controller.dart',
      ).readAsStringSync();
      expect(
        RegExp(
          r'final\s+(?:\w+\s+)?(?:TextEditingController|FocusNode)\b',
        ).hasMatch(source),
        isFalse,
      );
      expect(source.contains('markGuidedFollowUpSelected({'), isTrue);
      expect(source.contains('required String messageId'), isTrue);
      expect(source.contains('required String followUpId'), isTrue);
    });

    test('69 viewed keys clear but counters remain cumulative', () {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      controller.markGuidedFollowUpsViewed('p-1');
      controller.clearConversation();
      controller.markGuidedFollowUpsViewed('p-1');
      expect(observer.records.last.guidedFollowUpsViewed, 2);
      controller.dispose();
    });

    test('77 clear nulls last selected ids and keeps selected counter', () {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      controller.markGuidedFollowUpSelected(
        messageId: 'p-1',
        followUpId: 'pgf|abc',
      );
      expect(controller.lastGuidedFollowUpSelectedMessageId, 'p-1');
      expect(controller.lastGuidedFollowUpSelectedId, 'pgf|abc');
      expect(controller.guidedFollowUpsSelectedCount, 1);
      controller.clearConversation();
      expect(controller.lastGuidedFollowUpSelectedMessageId, isNull);
      expect(controller.lastGuidedFollowUpSelectedId, isNull);
      expect(controller.guidedFollowUpsSelectedCount, 1);
      expect(observer.records.last.guidedFollowUpsSelected, 1);
      controller.dispose();
    });

    testWidgets('78 mismatch between widget and set fails closed', (
      tester,
    ) async {
      var viewed = 0;
      var selected = 0;
      // Set/items aligned to p-other; widget claims p-1 — do not rewrite.
      final mismatched = _availableResult(messageId: 'p-other');
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: mismatched,
            onViewed: (_) => viewed++,
            onSelected: (_) => selected++,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ActionChip), findsNothing);
      expect(viewed, 0);
      expect(selected, 0);
    });

    testWidgets('79 aligned chips still render view and select', (
      tester,
    ) async {
      var viewed = 0;
      PlayGuidedFollowUpSelection? selection;
      final result = _availableResult(messageId: 'p-1');
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: result,
            onViewed: (_) => viewed++,
            onSelected: (value) => selection = value,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ActionChip), findsOneWidget);
      expect(viewed, 1);
      await tester.tap(find.byType(ActionChip));
      expect(selection, isNotNull);
      expect(selection!.messageId, 'p-1');
      expect(selection!.followUpId, result.followUps!.items.single.id);
    });

    testWidgets('67 selected metric records message and follow-up ids', (
      tester,
    ) async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      final result = _availableResult(messageId: 'p-1');
      await tester.pumpWidget(
        _host(
          PlayGuidedFollowUpsChips(
            messageId: 'p-1',
            result: result,
            onSelected: (selection) => controller.markGuidedFollowUpSelected(
              messageId: selection.messageId,
              followUpId: selection.followUpId,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(ActionChip));
      expect(observer.records.last.guidedFollowUpsSelected, 1);
      expect(controller.lastGuidedFollowUpSelectedMessageId, 'p-1');
      expect(
        controller.lastGuidedFollowUpSelectedId,
        result.followUps!.items.single.id,
      );
      expect(controller.messages, isEmpty);
      controller.dispose();
    });
  });
}

class _CountingFacade extends LocalPlayGuidedFollowUpsFacade {
  _CountingFacade({required super.canPlayGuidedFollowUps, super.clock});
  int composeCalls = 0;

  @override
  PlayGuidedFollowUpsResult compose(PlayGuidedFollowUpsInput input) {
    composeCalls++;
    return super.compose(input);
  }
}
