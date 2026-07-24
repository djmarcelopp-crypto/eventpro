import 'dart:async';

import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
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

PlayGuidedFollowUpsResult _availableResult({required String messageId}) {
  final item = _item(messageId: messageId);
  return PlayGuidedFollowUpsResult(
    status: PlayGuidedFollowUpsStatus.available,
    followUps: PlayGuidedFollowUpsSet(
      id: 'pgfs|$messageId',
      messageId: messageId,
      correlationId: 'c-1',
      items: [item],
      duplicatesCollapsed: 0,
    ),
    observation: const PlayGuidedFollowUpsObservation(
      guidedFollowUpSetsBuilt: 1,
      guidedFollowUpsBuilt: 1,
      guidedFollowUpDuplicatesCollapsed: 0,
      guidedFollowUpLimitedSets: 0,
      guidedFollowUpEmptySets: 0,
      guidedFollowUpFallbacks: 0,
    ),
  );
}

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

class _HoldPipeline extends PlayLocalPipeline {
  _HoldPipeline({required super.capabilities, super.clock});
  Completer<void>? _release;

  void release() {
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
    _release = Completer<void>();
    await _release!.future;
    final id = playMessageId ?? 'p-1';
    final continuity =
        LocalPlayFollowUpContinuityFacade(
          canPlayFollowUpContinuity: capabilities.canPlayFollowUpContinuity,
        ).compose(
          PlayFollowUpContinuationInput(
            followUpAnchor: followUpAnchor,
            originState: originState,
            userMessageId: userMessageId,
            playMessageId: id,
            correlationId: 'c-1',
          ),
        );
    return PlayPipelineResult(
      replyText: 'ok',
      intentType: AssistantIntentType.unknown,
      toolId: 'none',
      correlationId: 'c-1',
      guidedFollowUps: _availableResult(messageId: id),
      followUpContinuation: continuity,
    );
  }
}

void main() {
  final now = DateTime.utc(2026, 7, 24);
  DateTime clock() => now;

  final caps = AssistantCapabilities.localPlayUi();
  final catalog = PlayGuidedFollowUpCatalog.textOf(
    PlayGuidedFollowUpKind.provideEventContext,
  );

  group('FEATURE-018 continuity widgets', () {
    testWidgets('55 banner renders catalog copy when armed', (tester) async {
      final anchor = PlayFollowUpAnchor.fromGuidedFollowUp(
        followUpId: 'f1',
        sourceMessageId: 'p-1',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
      );
      await tester.pumpWidget(
        _host(
          PlayFollowUpContinuityBanner(
            anchor: anchor,
            phase: PlayFollowUpAnchorPhase.armed,
            onCancel: () {},
          ),
        ),
      );
      expect(find.text(catalog), findsOneWidget);
      expect(find.text('Remover associação'), findsOneWidget);
    });

    testWidgets('56 banner Semantics label present', (tester) async {
      final anchor = PlayFollowUpAnchor.fromGuidedFollowUp(
        followUpId: 'f1',
        sourceMessageId: 'p-1',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
      );
      await tester.pumpWidget(
        _host(
          PlayFollowUpContinuityBanner(
            anchor: anchor,
            phase: PlayFollowUpAnchorPhase.armed,
            onCancel: () {},
          ),
        ),
      );
      expect(find.text('Pergunta guiada associada'), findsOneWidget);
    });

    testWidgets('57 cancel button invokes callback', (tester) async {
      var cancelled = false;
      final anchor = PlayFollowUpAnchor.fromGuidedFollowUp(
        followUpId: 'f1',
        sourceMessageId: 'p-1',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
      );
      await tester.pumpWidget(
        _host(
          PlayFollowUpContinuityBanner(
            anchor: anchor,
            phase: PlayFollowUpAnchorPhase.armed,
            onCancel: () => cancelled = true,
          ),
        ),
      );
      await tester.tap(find.text('Remover associação'));
      expect(cancelled, isTrue);
    });

    testWidgets('58 cancel disabled when cancelEnabled false', (tester) async {
      var cancelled = false;
      final anchor = PlayFollowUpAnchor.fromGuidedFollowUp(
        followUpId: 'f1',
        sourceMessageId: 'p-1',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
      );
      await tester.pumpWidget(
        _host(
          PlayFollowUpContinuityBanner(
            anchor: anchor,
            phase: PlayFollowUpAnchorPhase.inFlight,
            cancelEnabled: false,
            onCancel: () => cancelled = true,
          ),
        ),
      );
      await tester.tap(find.text('Remover associação'));
      expect(cancelled, isFalse);
      expect(find.textContaining('Continuando'), findsOneWidget);
    });

    testWidgets('59 marker on user bubble when attached', (tester) async {
      final anchor = PlayFollowUpAnchor.fromGuidedFollowUp(
        followUpId: 'f1',
        sourceMessageId: 'p-1',
        kind: PlayGuidedFollowUpKind.provideEventContext,
        triggers: [
          PlayGuidedFollowUpTrigger(
            source: PlayGuidedFollowUpTriggerSource.limitation,
            code: 'insufficient_context',
            priorityRank: 1,
          ),
        ],
      );
      final cont = PlayFollowUpContinuation(
        anchor: anchor,
        userMessageId: 'u-1',
        playMessageId: 'p-2',
        correlationId: 'c-1',
        status: PlayFollowUpContinuationStatus.attached,
      );
      await tester.pumpWidget(
        _host(
          PlayMessageBubble(
            message: PlayMessageViewModel(
              id: 'u-1',
              role: PlayMessageRole.user,
              text: 'hello',
              createdAt: now,
              followUpContinuation: cont,
            ),
          ),
        ),
      );
      expect(find.text('Continuação de pergunta guiada'), findsOneWidget);
    });

    testWidgets('60 no marker without continuity', (tester) async {
      await tester.pumpWidget(
        _host(
          PlayMessageBubble(
            message: PlayMessageViewModel(
              id: 'u-1',
              role: PlayMessageRole.user,
              text: 'hello',
              createdAt: now,
            ),
          ),
        ),
      );
      expect(find.text('Continuação de pergunta guiada'), findsNothing);
    });

    testWidgets('61 workspace arms on chip select and shows banner', (
      tester,
    ) async {
      final pipe = _HoldPipeline(capabilities: caps, clock: clock);
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: pipe,
        clock: clock,
      );
      await tester.pumpWidget(
        _host(PlayWorkspacePanel(capabilities: caps, controller: c)),
      );
      // seed turn
      final sendFut = c.send('seed');
      pipe.release();
      await sendFut;
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ActionChip).first);
      await tester.pump();
      expect(c.followUpAnchorPhase, PlayFollowUpAnchorPhase.armed);
      expect(find.text('Remover associação'), findsOneWidget);
      c.dispose();
    });

    testWidgets('62 clear removes banner', (tester) async {
      final pipe = _HoldPipeline(capabilities: caps, clock: clock);
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: pipe,
        clock: clock,
      );
      await tester.pumpWidget(
        _host(PlayWorkspacePanel(capabilities: caps, controller: c)),
      );
      final sendFut = c.send('seed');
      pipe.release();
      await sendFut;
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ActionChip).first);
      await tester.pump();
      c.clearConversation();
      await tester.pump();
      expect(find.text('Remover associação'), findsNothing);
      c.dispose();
    });

    testWidgets('63 inFlight keeps banner visible', (tester) async {
      final pipe = _HoldPipeline(capabilities: caps, clock: clock);
      final c = PlayConversationController(
        capabilities: caps,
        pipeline: pipe,
        clock: clock,
      );
      await tester.pumpWidget(
        _host(PlayWorkspacePanel(capabilities: caps, controller: c)),
      );
      var fut = c.send('seed');
      pipe.release();
      await fut;
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ActionChip).first);
      await tester.pump();
      fut = c.send('go');
      await tester.pump();
      expect(c.followUpAnchorPhase, PlayFollowUpAnchorPhase.inFlight);
      expect(find.textContaining('Continuando'), findsOneWidget);
      pipe.release();
      await fut;
      await tester.pump();
      c.dispose();
    });

    testWidgets('64 debug panel gated by capability', (tester) async {
      await tester.pumpWidget(
        _host(
          PlayFollowUpContinuityDebugPanel(
            model: const PlayFollowUpContinuityDebugViewModel(enabled: false),
          ),
        ),
      );
      expect(find.textContaining('Follow-up Continuity Debug'), findsNothing);
    });
  });
}
