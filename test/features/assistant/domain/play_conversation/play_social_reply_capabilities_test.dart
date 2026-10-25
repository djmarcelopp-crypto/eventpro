import 'package:eventpro/features/assistant/domain/play_conversation/play_conversation.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-1 — as respostas de identidade e capacidade vêm do registry.
///
/// Antes, "quem é você?" e "o que você sabe fazer?" prometiam contratos,
/// financeiro e operações numa lista fixa — módulos que não estão conectados.
/// Agora a promessa é derivada das ferramentas habilitadas.
void main() {
  const composer = PlaySocialReplyComposer();
  final now = DateTime.utc(2026, 7, 23, 12);
  final caps = AssistantCapabilities.localPlayUi();
  final capsWithWrite = caps.copyWith(canExecuteCreateEvent: true);

  String answer(PlayConversationalIntentKind kind, AssistantCapabilities c) =>
      composer.compose(
        kind: kind,
        now: now,
        introduced: true,
        assistantTurns: 1,
        capabilities: c,
      );

  group('CP-1 identidade e capacidade', () {
    test('identidade lista só módulo conectado', () {
      final text = answer(PlayConversationalIntentKind.identity, caps);

      expect(text, contains('consultar sua agenda'));
      expect(text, contains('seus orçamentos'));
      expect(text, contains('seus clientes'));
      expect(text, contains('seu estoque'));
      expect(text, contains('seus contratos'));
      expect(text, contains('suas operações'));
      expect(text, contains('sua logística'));
      // Nada de prometer o que ainda não está conectado.
      expect(text.toLowerCase(), isNot(contains('financeiro')));
      expect(text.toLowerCase(), isNot(contains('faturamento')));
      expect(text.toLowerCase(), isNot(contains('equipe')));
    });

    test('capacidade lista só módulo conectado', () {
      final text = answer(PlayConversationalIntentKind.capability, caps);

      expect(text, contains('OPPER PRO'));
      expect(text, contains('consultar sua agenda'));
      expect(text, contains('seus contratos'));
      expect(text.toLowerCase(), isNot(contains('financeiro')));
    });

    test('escrita só é prometida com confirmação e quando habilitada', () {
      final semEscrita = answer(PlayConversationalIntentKind.capability, caps);
      expect(semEscrita.toLowerCase(), isNot(contains('confirmação')));

      final comEscrita = answer(
        PlayConversationalIntentKind.capability,
        capsWithWrite,
      );
      expect(comEscrita, contains('com sua confirmação'));
    });

    test('capability desligada não aparece na resposta', () {
      const onlyAgenda = AssistantCapabilities(
        canExecuteStructuredAgendaRead: true,
      );
      final text = answer(PlayConversationalIntentKind.capability, onlyAgenda);

      expect(text, contains('consultar sua agenda'));
      expect(text, isNot(contains('orçamentos')));
      expect(text, isNot(contains('estoque')));
      expect(text, isNot(contains('clientes')));
    });

    test('sem nenhuma capability, não promete nada', () {
      const off = AssistantCapabilities();
      for (final kind in [
        PlayConversationalIntentKind.identity,
        PlayConversationalIntentKind.capability,
      ]) {
        final text = answer(kind, off);
        expect(text, isNotEmpty);
        expect(text, isNot(contains('consultar')));
      }
    });

    test('saudação social não é afetada', () {
      final text = composer.compose(
        kind: PlayConversationalIntentKind.greeting,
        now: now,
        introduced: true,
        assistantTurns: 0,
        capabilities: caps,
      );

      expect(text, contains('Boa tarde'));
    });

    test('a resposta nunca usa o texto genérico de recusa', () {
      for (final kind in [
        PlayConversationalIntentKind.identity,
        PlayConversationalIntentKind.capability,
      ]) {
        final text = answer(kind, caps);
        expect(text, isNot(contains('Ainda não tenho essa informação')));
      }
    });
  });
}
