import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';

void main() {
  const resolver = PlayAgendaActionIntentResolver();

  group('CAMADA 2 — READ x ACTION (gramática, não lista de frases)', () {
    test('perguntas de leitura continuam sendo leitura', () {
      for (final text in const [
        'O que tenho amanhã?',
        'Qual meu próximo evento?',
        'Estou livre sábado?',
        'Como está minha agenda hoje?',
        'Quais eventos tenho essa semana?',
        'Me mostra a agenda de sexta',
        'Tem algum evento dia 27?',
      ]) {
        expect(
          resolver.resolve(text).isMutation,
          isFalse,
          reason: 'não deveria virar ação: $text',
        );
      }
    });

    test('frases naturais de criação viram CREATE_EVENT', () {
      for (final text in const [
        'Marca um aniversário dia 10 às 18h.',
        'Coloca um evento dia 15 às 20h.',
        'Agenda uma reunião amanhã às 14h.',
        'Quero colocar João na agenda sexta às 19h.',
        'Cria um evento para 12/12/2026 às 20h',
        'Marque uma reunião dia 10 às 18h',
        'Cadastra aí uma formatura pro dia 12/12/2026',
        'Preciso reservar o salão para o casamento dia 05/05/2027',
        'Pode incluir uma visita técnica amanhã às 9h',
        'Quero que agende um aniversário para o dia 10-10-2026 às 18h',
        'consegue montar um evento para 200 pessoas para dia 10-10-2026',
        'Organiza uma festa dia 20 às 22h',
      ]) {
        expect(
          resolver.resolve(text).kind,
          PlayAgendaActionKind.createEvent,
          reason: 'deveria ser criação: $text',
        );
      }
    });

    test('verbo de criação sem alvo da agenda não é ação', () {
      expect(resolver.resolve('Cria um orçamento novo').isMutation, isFalse);
      expect(resolver.resolve('Cadastra um cliente novo').isMutation, isFalse);
    });

    test('negação desliga a mutação', () {
      for (final text in const [
        'não agende nada para amanhã',
        'nunca marque reunião de manhã',
        'não cria evento nenhum',
      ]) {
        expect(resolver.resolve(text).isMutation, isFalse, reason: text);
      }
    });

    test('cancelamento e alteração são reconhecidos separadamente', () {
      expect(
        resolver.resolve('cancela o show de sábado').kind,
        PlayAgendaActionKind.cancelEvent,
      );
      expect(
        resolver.resolve('desmarca a reunião de sexta').kind,
        PlayAgendaActionKind.cancelEvent,
      );
      expect(
        resolver.resolve('altera o evento de sexta').kind,
        PlayAgendaActionKind.editEvent,
      );
      expect(
        resolver.resolve('reagenda o ensaio para segunda').kind,
        PlayAgendaActionKind.editEvent,
      );
    });

    test('a classificação é estrutural: frases inéditas também funcionam', () {
      // Nenhuma das frases abaixo está em qualquer lista literal do código.
      expect(
        resolver.resolve('coloca aí na agenda um treinamento dia 3 às 8h').kind,
        PlayAgendaActionKind.createEvent,
      );
      expect(
        resolver.resolve('insere um almoço com o cliente dia 9 às 12h').kind,
        PlayAgendaActionKind.createEvent,
      );
      expect(
        resolver.resolve('quero registrar uma entrega para amanhã às 7h').kind,
        PlayAgendaActionKind.createEvent,
      );
    });

    test('isCreateVerb ajuda a não confundir verbo com nome do evento', () {
      expect(PlayAgendaActionIntentResolver.isCreateVerb('agendar'), isTrue);
      expect(PlayAgendaActionIntentResolver.isCreateVerb('marquei'), isTrue);
      expect(PlayAgendaActionIntentResolver.isCreateVerb('aniversario'), isFalse);
      expect(PlayAgendaActionIntentResolver.isAnyMutationVerb('cancelei'), isTrue);
    });
  });
}
