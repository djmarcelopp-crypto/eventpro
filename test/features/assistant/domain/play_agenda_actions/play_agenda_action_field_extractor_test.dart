import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';

void main() {
  final now = DateTime.utc(2026, 7, 23, 12);
  final extractor = PlayAgendaActionFieldExtractor(clock: () => now);

  group('CAMADA 2 — extração determinística de campos', () {
    test('nunca inventa dado estruturado a partir de conversa solta', () {
      final fields = extractor.extract('oi, tudo bem?');

      // Nenhuma data, horário, convidado, local ou observação é criada.
      expect(fields.day, isNull);
      expect(fields.startMinutes, isNull);
      expect(fields.endMinutes, isNull);
      expect(fields.guestCount, isNull);
      expect(fields.venue, isNull);
      expect(fields.notes, isNull);
      expect(fields.clientName, isNull);
      expect(fields.toDeterministicMap()['persists'], isFalse);
    });

    test('dados completos em um turno', () {
      final fields = extractor.extract(
        'Quero agendar um aniversário para 10/10/2026 das 18h às 23h',
      );

      expect(fields.title, 'Aniversário');
      expect(fields.day, DateTime(2026, 10, 10));
      expect(fields.startMinutes, 18 * 60);
      expect(fields.endMinutes, 23 * 60);
    });

    test('data explícita com hífen e quantidade de pessoas', () {
      final fields = extractor.extract(
        'consegue montar um evento para 200 pessoas para dia 10-10-2026',
      );

      expect(fields.day, DateTime(2026, 10, 10));
      expect(fields.guestCount, 200);
      // Um único horário informado é início sem término — nunca inventa fim.
      expect(fields.startMinutes, isNull);
      expect(fields.endMinutes, isNull);
    });

    test('"até as 22h" é término, não início', () {
      final fields = extractor.extract('até as 22h');

      expect(fields.startMinutes, isNull);
      expect(fields.endMinutes, 22 * 60);
    });

    test('conectores de horário nunca viram título', () {
      for (final text in const [
        'até 23h',
        'das 18h',
        'às 20h',
        'entre 18h e 20h',
        'de 19h até 21h',
      ]) {
        expect(
          extractor.extract(text).title,
          isNull,
          reason: 'não deveria virar título: $text',
        );
      }
    });

    test('local, observação e cliente têm campos próprios', () {
      final fields = extractor.extract(
        'Aniversário dia 10/10/2026 às 18h local: Espaço Aurora '
        'cliente Ana Souza obs: levar gerador',
      );

      expect(fields.venue, 'Espaço Aurora');
      expect(fields.clientName, 'Ana Souza');
      expect(fields.notes, 'levar gerador');
      // O cliente informado é preservado no nome (o local já tem campo próprio
      // e viaja em Observações).
      expect(fields.title, 'Aniversário com Ana Souza');
    });

    test('datas relativas usam o relógio injetado', () {
      final fields = extractor.extract('Agenda uma reunião amanhã às 14h');

      expect(fields.day, DateTime(2026, 7, 24));
      expect(fields.startMinutes, 14 * 60);
      expect(fields.title, 'Reunião');
    });

    test('nome na agenda vence os verbos do pedido', () {
      final fields = extractor.extract(
        'Quero colocar João na agenda 12/10/2026 às 19h até 22h',
      );

      // O nome entra exatamente como o usuário escreveu (acentos incluídos).
      expect(fields.title, 'João');
      expect(fields.day, DateTime(2026, 10, 12));
      expect(fields.startMinutes, 19 * 60);
      expect(fields.endMinutes, 22 * 60);
    });
  });

  group('CAMADA 2 — sessão multi-turno (nunca reinicia a conversa)', () {
    test('pergunta um campo por vez, na ordem do fluxo', () {
      var session = const PlayAgendaActionSession();
      expect(session.nextQuestion, contains('nome do evento'));

      session = session.merge(extractor.extract('Aniversário'));
      expect(session.nextQuestion, contains('qual dia'));

      session = session.merge(extractor.extract('dia 10/10/2026'));
      expect(session.nextQuestion, contains('horário de início'));

      session = session.merge(extractor.extract('às 18h'));
      expect(session.nextQuestion, contains('horário de término'));

      session = session.merge(extractor.extract('até 23h'));
      expect(session.nextQuestion, isNull);
      expect(session.isComplete, isTrue);
    });

    test('cada informação nova zera a confirmação anterior', () {
      final confirmed = const PlayAgendaActionSession(
        title: 'Aniversário',
        awaitingConfirmation: true,
      );

      final changed = confirmed.merge(extractor.extract('às 18h'));

      expect(changed.awaitingConfirmation, isFalse);
      expect(changed.title, 'Aniversário');
    });

    test('o que o usuário repete agora vence o que foi dito antes', () {
      final session = const PlayAgendaActionSession(
        title: 'Aniversário',
        startMinutes: 18 * 60,
      ).merge(extractor.extract('não, às 20h'));

      expect(session.startMinutes, 20 * 60);
    });

    test('local, convidados e cliente entram em Observações (campo existente)',
        () {
      final session = const PlayAgendaActionSession(
        title: 'Aniversário',
      ).merge(
        extractor.extract(
          'local: Espaço Aurora cliente Ana 200 pessoas obs: levar gerador',
        ),
      );

      expect(session.venue, 'Espaço Aurora');
      expect(session.clientName, 'Ana');
      expect(session.guestCount, 200);
      expect(session.composedNotes, contains('Local: Espaço Aurora'));
      expect(session.composedNotes, contains('200 convidados'));
      expect(session.composedNotes, contains('Cliente: Ana'));
      expect(session.composedNotes, contains('levar gerador'));
      // O request usa o campo Observações já existente do AgendaBlock.
      expect(session.toRequest().notes, session.composedNotes);
    });

    test('describe() nunca afirma que algo foi criado', () {
      final session = const PlayAgendaActionSession(
        title: 'Aniversário',
      ).merge(
        extractor.extract(
          'Aniversário dia 10/10/2026 das 18h às 23h',
        ),
      );

      final description = session.describe();

      expect(description, contains("'Aniversário'"));
      expect(description, contains('10/10/2026'));
      expect(description, contains('18:00'));
      expect(description, contains('23:00'));
      expect(description, isNot(contains('criado')));
      expect(description, isNot(contains('agendado')));
      expect(session.toDeterministicMap()['persists'], isFalse);
      expect(session.toDeterministicMap()['altersErp'], isFalse);
    });

    test('afirmação e recusa são reconhecidas deterministicamente', () {
      for (final text in const ['sim', 'pode', 'pode criar', 'confirmo', 'ok']) {
        expect(PlayAgendaActionSession.isAffirmation(text), isTrue, reason: text);
      }
      for (final text in const ['não', 'nao', 'deixa pra lá', 'cancela']) {
        expect(PlayAgendaActionSession.isDenial(text), isTrue, reason: text);
      }
    });

    test('sem data ainda não há janela para escrever', () {
      final session = const PlayAgendaActionSession().merge(
        extractor.extract('Aniversário às 18h até 23h'),
      );

      expect(session.day, isNull);
      expect(session.start, isNull);
      expect(session.toRequest().hasWindow, isFalse);
    });
  });

  group('CAMADA 2 — ajustes da homologação (horário, contexto e resumo)', () {
    test('horário inicial e horário final explícitos são preservados', () {
      final fields = extractor.extract('reunião das 08:00 às 09:30');

      expect(fields.startMinutes, 8 * 60);
      expect(fields.endMinutes, 9 * 60 + 30);
    });

    test('conector de várias palavras não descarta o término informado', () {
      for (final text in const [
        'reunião das 8h até as 9h30',
        'reunião 08:00 até as 09:30',
        'reunião das 8h da manhã até as 9h30',
        'reunião começa 8h e termina às 9h30',
        'reunião de 8h para 9h30',
      ]) {
        final fields = extractor.extract(text);

        expect(fields.startMinutes, 8 * 60, reason: text);
        expect(fields.endMinutes, 9 * 60 + 30, reason: text);
      }
    });

    test('horário truncado é perguntado de novo, nunca completado', () {
      for (final text in const ['9:3', 'às 9:', 'das 9h3']) {
        final fields = extractor.extract(text);

        expect(fields.startMinutes, isNull, reason: text);
        expect(fields.endMinutes, isNull, reason: text);
        // Horário picado também não vira nome do evento.
        expect(fields.title, isNull, reason: text);
      }
    });

    test('resposta seca ao "E o horário de término?" é o término', () {
      final fields = extractor.extract(
        '9:30',
        answering: PlayAgendaActionSlot.end,
      );

      expect(fields.startMinutes, isNull);
      expect(fields.endMinutes, 9 * 60 + 30);
    });

    test('resposta seca ao "Qual o horário de início?" é o início', () {
      final fields = extractor.extract(
        '08:00',
        answering: PlayAgendaActionSlot.start,
      );

      expect(fields.startMinutes, 8 * 60);
      expect(fields.endMinutes, isNull);
    });

    test('janela completa continua valendo mesmo com um slot perguntado', () {
      final fields = extractor.extract(
        'das 8:00 às 9:30',
        answering: PlayAgendaActionSlot.end,
      );

      expect(fields.startMinutes, 8 * 60);
      expect(fields.endMinutes, 9 * 60 + 30);
    });

    test('local informado sem dois-pontos vira campo próprio, fora do nome', () {
      final fields = extractor.extract('reunião com Daniella, local escritório');

      expect(fields.venue, 'Escritório');
      expect(fields.title, 'Reunião com Daniella');
    });

    test('cliente e contexto informados compõem o nome do evento', () {
      final fields = extractor.extract(
        'compromisso reunião com cliente Daniella, aniversário de 1 ano, '
        'local escritório, 28/09/2026 das 08:00 às 09:30',
      );

      expect(fields.title, 'Reunião com Daniella — aniversário de 1 ano');
      expect(fields.clientName, 'Daniella');
      expect(fields.venue, 'Escritório');
      expect(fields.day, DateTime(2026, 9, 28));
      expect(fields.startMinutes, 8 * 60);
      expect(fields.endMinutes, 9 * 60 + 30);
    });

    test('sessão multi-turno: responder o término não sobrescreve o início', () {
      final pending = const PlayAgendaActionSession().merge(
        extractor.extract(
          'Reunião com Daniella em 28/09/2026 das 8:00',
        ),
      );

      expect(pending.pendingSlot, PlayAgendaActionSlot.end);
      expect(pending.nextQuestion, contains('horário de término'));

      final answered = pending.merge(
        extractor.extract('9:30', answering: pending.pendingSlot),
      );

      expect(answered.startMinutes, 8 * 60, reason: 'o 08:00 continua 08:00');
      expect(answered.endMinutes, 9 * 60 + 30);
      expect(answered.isComplete, isTrue);
    });

    test('sessão multi-turno: o slot perguntado segue a ordem do fluxo', () {
      var session = const PlayAgendaActionSession();
      expect(session.pendingSlot, PlayAgendaActionSlot.title);

      session = session.merge(extractor.extract('Formatura'));
      expect(session.pendingSlot, PlayAgendaActionSlot.day);

      session = session.merge(
        extractor.extract('28/09/2026', answering: session.pendingSlot),
      );
      expect(session.pendingSlot, PlayAgendaActionSlot.start);

      session = session.merge(
        extractor.extract('20h', answering: session.pendingSlot),
      );
      expect(session.pendingSlot, PlayAgendaActionSlot.end);

      session = session.merge(
        extractor.extract('23h', answering: session.pendingSlot),
      );
      expect(session.pendingSlot, isNull);
      expect(session.startMinutes, 20 * 60);
      expect(session.endMinutes, 23 * 60);
      expect(session.isComplete, isTrue);
    });

    test('resumo da sessão é o mesmo texto do payload a gravar', () {
      final session = const PlayAgendaActionSession().merge(
        extractor.extract(
          'compromisso reunião com cliente Daniella, aniversário de 1 ano, '
          'local escritório, 28/09/2026 das 8:00 até as 9:30',
        ),
      );
      final request = session.toRequest();

      expect(
        session.describe(),
        PlayAgendaEventSummary.description(
          title: request.title,
          start: request.start,
          end: request.end,
          venue: request.venue,
        ),
      );
      expect(
        session.describe(),
        "'Reunião com Daniella — aniversário de 1 ano' em 28/09/2026, "
        'das 08:00 às 09:30, no Escritório',
      );
      expect(request.notes, contains('Local: Escritório'));
      expect(request.notes, contains('Cliente: Daniella'));
    });
  });
}
