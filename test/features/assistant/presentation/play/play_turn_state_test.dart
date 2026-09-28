import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import 'package:eventpro/features/assistant/domain/play_model_context/play_model_conversation_turn.dart';
import 'package:eventpro/features/assistant/domain/play_synthesis/play_synthesis.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/presentation/play/play_turn_state.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P1 — `PlayTurnState` consolidou os nove campos de estado soltos do
/// `PlayLocalPipeline`. Esta suíte prova duas coisas:
///
/// * **equivalência** — o reset limpa exatamente o mesmo conjunto de campos que
///   `clearContextMemory()` limpava antes, e deixa `seq` intocado;
/// * **continuidade** — pela superfície pública (`process` / `clearContextMemory`),
///   a conversa se comporta como antes: a apresentação volta depois do clear e
///   os `correlationId` continuam únicos e crescentes.
void main() {
  final now = DateTime.utc(2026, 7, 23, 12);

  PlayLocalPipeline pipeline() => PlayLocalPipeline(
    capabilities: const AssistantCapabilities(canPlayConversationalBase: true),
    clock: () => now,
  );

  /// Preenche o estado com valores não-default cobrindo os nove campos.
  PlayTurnState populated() {
    final state = PlayTurnState()
      ..seq = 7
      ..lastSynthesisResponse = const PlaySynthesisResponse(
        kind: PlaySynthesisKind.answered,
        summary: 'resposta anterior',
      )
      ..followUpContext = const PlayFollowUpContext(
        items: [
          PlayFollowUpItem(title: 'Passagem de som', venue: 'Rancho do Vale'),
        ],
        moduleId: 'agenda',
      )
      ..lastWindowLabel = 'amanhã'
      ..lastWindowFrom = DateTime.utc(2026, 7, 24)
      ..lastWindowClear = true
      ..pendingAgendaAction = const PlayAgendaActionSession(
        title: 'Aniversário',
        awaitingConfirmation: true,
      )
      ..assistantTurns = 3;
    state.conversationTurns.add(
      const PlayModelConversationTurn(userBlock: 'oi', assistantText: 'Olá!'),
    );
    return state;
  }

  group('CP-P1 — PlayTurnState: equivalência do reset', () {
    test('o valor inicial é o mesmo dos campos que existiam antes', () {
      final state = PlayTurnState();

      expect(state.seq, 0);
      expect(state.lastSynthesisResponse, isNull);
      expect(state.conversationTurns, isEmpty);
      expect(state.followUpContext, isNull);
      expect(state.lastWindowLabel, isNull);
      expect(state.lastWindowFrom, isNull);
      expect(state.lastWindowClear, isFalse);
      expect(state.pendingAgendaAction, isNull);
      expect(state.assistantTurns, 0);
    });

    test('resetConversation limpa os oito campos de conversa', () {
      final state = populated()..resetConversation();

      expect(state.lastSynthesisResponse, isNull);
      expect(state.conversationTurns, isEmpty);
      expect(state.followUpContext, isNull);
      expect(state.lastWindowLabel, isNull);
      expect(state.lastWindowFrom, isNull);
      expect(state.lastWindowClear, isFalse);
      expect(state.pendingAgendaAction, isNull);
      expect(state.assistantTurns, 0);
    });

    test('resetConversation NÃO reseta seq (ids seguem únicos)', () {
      final state = populated()..resetConversation();

      expect(state.seq, 7);
    });

    test('conversationTurns é limpo no lugar, preservando a identidade', () {
      final state = populated();
      final reference = state.conversationTurns;

      state.resetConversation();

      // Equivalente ao `final List` + `.clear()` anterior: quem já segurava a
      // referência vê a lista vazia, em vez de uma instância nova.
      expect(identical(state.conversationTurns, reference), isTrue);
      expect(reference, isEmpty);
    });
  });

  group('CP-P1 — pipeline: continuidade preservada', () {
    test('a apresentação acontece uma única vez por conversa', () async {
      final p = pipeline();

      final first = await p.process('oi');
      expect(first.replyText, contains('Sou o DJ PRO AI'));

      final second = await p.process('tudo bem?');
      expect(second.replyText, isNot(contains('Sou o DJ PRO AI')));
    });

    test(
      'clearContextMemory reinicia a conversa e a apresentação volta',
      () async {
        final p = pipeline();

        final first = await p.process('oi');
        expect(first.replyText, contains('Sou o DJ PRO AI'));

        await p.process('tudo bem?');
        p.clearContextMemory();

        final afterClear = await p.process('oi');
        expect(afterClear.replyText, contains('Sou o DJ PRO AI'));
      },
    );

    test('clearContextMemory não reseta o contador de ids', () async {
      final p = pipeline();

      final first = await p.process('oi');
      await p.process('tudo bem?');
      p.clearContextMemory();
      final afterClear = await p.process('oi');

      final firstSeq = first.correlationId.split('-')[1];
      final afterSeq = afterClear.correlationId.split('-')[1];
      expect(firstSeq, '1');
      // Se `seq` tivesse voltado a zero, o id repetiria o primeiro.
      expect(afterSeq, '3');
      expect(afterClear.correlationId, isNot(first.correlationId));
    });

    test('o id de correlação preserva o formato anterior', () async {
      final p = pipeline();

      final result = await p.process('oi');
      // Formato `play-<seq>-<millis>`, exatamente como antes do CP-P1.
      expect(result.correlationId, 'play-1-${now.millisecondsSinceEpoch}');
    });
  });
}
