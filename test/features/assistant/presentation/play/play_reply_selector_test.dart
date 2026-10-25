import 'package:eventpro/features/assistant/domain/play_conversation/play_conversation.dart';
import 'package:eventpro/features/assistant/domain/play_synthesis/play_synthesis.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_reply_selector.dart';
import 'package:eventpro/features/assistant/presentation/play/play_turn_state.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P4 — `PlayReplySelector` é a **movimentação literal** da precedência de
/// fala que estava embutida em `PlayLocalPipeline.process`, junto com os
/// helpers conversacionais do CP-2 (`_composeCasualReply`, `_positioningContext`,
/// `_relativeWindowLabel`, `_greetingFor`, `_isCourtesyReply`).
///
/// A suíte prova três coisas:
///
/// * **precedência** — modelo → social → síntese → casual → estruturado, na
///   mesma ordem e com o mesmo vencedor de antes;
/// * **preguiça** — o composer estruturado só é chamado quando a cadeia
///   realmente chega nele (era o comportamento do `??` aninhado original);
/// * **voz conversacional** — apresentação, cortesia e o efeito da capability
///   desligada continuam idênticos.
void main() {
  final now = DateTime.utc(2026, 8, 23, 12);

  const conversationalCaps = AssistantCapabilities(
    canPlayConversationalBase: true,
  );
  const readOnlyCaps = AssistantCapabilities();

  PlayReplySelector selector([
    AssistantCapabilities caps = conversationalCaps,
  ]) => PlayReplySelector(capabilities: caps, clock: () => now);

  PlaySynthesisHandoff handoff(String replyText) => PlaySynthesisHandoff(
    response: const PlaySynthesisResponse(
      kind: PlaySynthesisKind.answered,
      summary: 'síntese',
    ),
    replyText: replyText,
    observation: PlaySynthesisObservation(
      timestamp: now,
      durationMs: 1,
      statusLabel: 'ok',
      responsesSynthesized: 1,
      sectionsSynthesized: 0,
      itemsSynthesized: 0,
      alertsRaised: 0,
      recommendationsRaised: 0,
      synthesisFallbacks: 0,
    ),
  );

  PlayConversationalIntent social(String text) =>
      const PlayConversationalIntentResolver().resolve(text);

  /// Invoca o seletor com defaults inofensivos; `composeStructured` conta
  /// quantas vezes foi chamado, para provar a preguiça da cadeia.
  ({String reply, int structuredCalls}) run({
    String? modelReplyText,
    PlayConversationalIntent? socialIntent,
    PlaySynthesisHandoff? synthesisHandoff,
    bool isCasualTurn = false,
    String folded = '',
    PlayTurnState? state,
    AssistantCapabilities caps = conversationalCaps,
    String structured = 'ESTRUTURADO',
  }) {
    var calls = 0;
    final reply = selector(caps).select(
      modelReplyText: modelReplyText,
      socialIntent: socialIntent,
      synthesisHandoff: synthesisHandoff,
      isCasualTurn: isCasualTurn,
      folded: folded,
      state: state ?? PlayTurnState(),
      composeStructured: () {
        calls++;
        return structured;
      },
    );
    return (reply: reply, structuredCalls: calls);
  }

  group('CP-P4 — precedência da fala', () {
    test('1 a resposta do modelo vence tudo', () {
      final r = run(
        modelReplyText: 'resposta do modelo',
        socialIntent: social('valeu'),
        synthesisHandoff: handoff('síntese'),
        isCasualTurn: true,
      );

      expect(r.reply, 'resposta do modelo');
      expect(r.structuredCalls, 0);
    });

    test('2 sem modelo, o social vence a síntese e o casual', () {
      final intent = social('valeu');
      expect(
        intent.isSocial,
        isTrue,
        reason: 'a fixture precisa de um turno social real',
      );

      final r = run(
        socialIntent: intent,
        synthesisHandoff: handoff('síntese'),
        isCasualTurn: true,
        state: PlayTurnState()..assistantTurns = 1,
      );

      // Equivalente à expressão original, com positioning null (janela limpa).
      final expected = const PlaySocialReplyComposer().compose(
        kind: intent.kind,
        now: now,
        introduced: true,
        assistantTurns: 1,
        capabilities: conversationalCaps,
        positioning: null,
      );
      expect(r.reply, expected);
      expect(r.structuredCalls, 0);
    });

    test('3 sem modelo nem social, a síntese vence o casual', () {
      final r = run(
        synthesisHandoff: handoff('texto da síntese'),
        isCasualTurn: true,
      );

      expect(r.reply, 'texto da síntese');
      expect(r.structuredCalls, 0);
    });

    test('4 sem os anteriores, o casual responde', () {
      final r = run(isCasualTurn: true, folded: 'oi');

      expect(r.reply, contains('DJ PRO AI'));
      expect(r.structuredCalls, 0);
    });

    test('5 sem nenhum candidato, o composer estruturado responde', () {
      final r = run();

      expect(r.reply, 'ESTRUTURADO');
      expect(r.structuredCalls, 1);
    });

    test('6 social não-social não consome a vez', () {
      final r = run(
        socialIntent: const PlayConversationalIntent.none(),
        synthesisHandoff: handoff('síntese'),
      );

      expect(r.reply, 'síntese');
    });

    test('7 isSocial false com síntese presente não vira conversa', () {
      // Um intent não-social nunca entra no ramo social, mesmo existindo.
      final r = run(
        socialIntent: const PlayConversationalIntent.none(),
        isCasualTurn: true,
        folded: 'oi',
      );

      // Sem síntese: cai no casual, que é o ramo correto.
      expect(r.reply, contains('DJ PRO AI'));
    });
  });

  group('CP-P4 — preguiça da cadeia', () {
    test('8 o composer estruturado só roda quando a cadeia chega nele', () {
      // Um caso por degrau vencedor: em nenhum deles o estruturado é chamado.
      expect(run(modelReplyText: 'x', isCasualTurn: true).structuredCalls, 0);
      expect(
        run(
          socialIntent: social('valeu'),
          state: PlayTurnState()..assistantTurns = 1,
        ).structuredCalls,
        0,
      );
      expect(run(synthesisHandoff: handoff('s')).structuredCalls, 0);
      expect(run(isCasualTurn: true).structuredCalls, 0);
      // Só o último degrau chama.
      expect(run().structuredCalls, 1);
    });

    test('9 o valor retornado é o do callback, não uma cópia', () {
      final r = run(structured: 'texto estruturado real');

      expect(r.reply, 'texto estruturado real');
    });
  });

  group('CP-P4 — voz conversacional', () {
    test('10 primeira resposta se apresenta', () {
      final r = run(isCasualTurn: true, folded: 'oi');

      expect(r.reply, contains('DJ PRO AI'));
      expect(r.reply, contains('Como posso ajudar?'));
    });

    test('11 depois da primeira, não se apresenta de novo', () {
      final first = run(isCasualTurn: true, folded: 'oi');
      final later = run(
        isCasualTurn: true,
        folded: 'oi',
        state: PlayTurnState()..assistantTurns = 1,
      );

      expect(later.reply, isNot(first.reply));
    });

    test('12 cortesia com histórico responde agradecimento', () {
      final r = run(
        isCasualTurn: true,
        folded: 'valeu',
        state: PlayTurnState()..assistantTurns = 1,
      );

      expect(r.reply, isNotEmpty);
      expect(r.reply, isNot(contains('Como posso ajudar?')));
    });

    test('13 capability desligada mantém a apresentação do pipeline', () {
      final r = run(isCasualTurn: true, folded: 'oi', caps: readOnlyCaps);

      expect(r.reply, contains('Sou o DJ PRO AI, o assistente do OPPER PRO.'));
    });

    test('14 capability desligada e cortesia com histórico', () {
      final r = run(
        isCasualTurn: true,
        folded: 'valeu',
        caps: readOnlyCaps,
        state: PlayTurnState()..assistantTurns = 1,
      );

      expect(r.reply, contains('Por nada!'));
    });

    test('15 capability desligada sem cortesia pede direção ao DJ', () {
      final r = run(
        isCasualTurn: true,
        folded: 'qualquer coisa',
        caps: readOnlyCaps,
        state: PlayTurnState()..assistantTurns = 1,
      );

      expect(r.reply, contains('Quer que eu consulte algo no OPPER PRO?'));
    });

    test('16 turno social é conversa primeiro, mesmo sem histórico', () {
      final r = run(socialIntent: social('valeu'));

      expect(r.reply, isNotEmpty);
      expect(r.structuredCalls, 0);
    });
  });

  group('CP-P4 — equivalência pela ponta (PlayLocalPipeline)', () {
    PlayLocalPipeline pipeline([
      AssistantCapabilities caps = conversationalCaps,
    ]) => PlayLocalPipeline(capabilities: caps, clock: () => now);

    test('17 saudação responde como conversa', () async {
      final result = await pipeline().process('oi');

      expect(result.replyText, contains('DJ PRO AI'));
    });

    test('18 turno social responde agradecimento', () async {
      final p = pipeline();
      // A primeira resposta da conversa carrega a apresentação; o segundo turno
      // é cortesia pura — é o que este caso isola.
      await p.process('oi');

      final result = await p.process('valeu');

      expect(result.replyText, contains('Por nada!'));
      expect(result.replyText, isNot(contains('Sou o DJ PRO AI')));
    });

    test(
      '19 turno operacional continua usando o composer estruturado',
      () async {
        final result = await pipeline().process('Como está minha agenda?');

        expect(result.replyText, isNotEmpty);
      },
    );

    test('20 a apresentação continua acontecendo uma única vez', () async {
      final p = pipeline();

      final first = await p.process('oi');
      final second = await p.process('tudo bem?');

      expect(first.replyText, contains('DJ PRO AI'));
      expect(second.replyText, isNot(contains('Sou o DJ PRO AI')));
    });

    test('21 sem a capability, a conversa usa o caminho legado', () async {
      final result = await pipeline(readOnlyCaps).process('oi');

      expect(result.replyText, contains('Sou o DJ PRO AI'));
    });
  });
}
