// CP-3 (v36) — o fatiamento do evento em intervalos concretos.
//
// Este é o ponto ÚNICO onde um evento vira tempo real: Agenda, Equipamento,
// Equipe e Veículo consomem [EventDaySpanBuilder]. Se ele divergir, os quatro
// divergem juntos — por isso a cobertura aqui é a mais densa do checkpoint.
//
// O teste mais importante do arquivo é o da REGRESSÃO DO MULTI-DIA CONTÍNUO:
// um evento de 07 a 08/11 das 18:00 às 02:00 tem que produzir UM intervalo
// (`07/11 18:00` → `08/11 02:00`), exatamente como antes da v36. Se ele virasse
// dois, todo orçamento multi-dia já existente passaria a ocupar duas noites e a
// disponibilidade mudaria retroativamente.
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/utils/event_day_span_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventDaySpanBuilder — caminho CONTÍNUO (legado)', () {
    test(
      'REGRESSÃO: multi-dia 18:00→02:00 gera UM ÚNICO intervalo, como antes '
      'da v36',
      () {
        final snapshot = QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
          startTime: '18:00',
          endTime: '02:00',
        );

        final spans = EventDaySpanBuilder.build(snapshot);

        expect(
          spans,
          hasLength(1),
          reason:
              'o casamento que atravessa a meia-noite é UM compromisso '
              'noturno. Fatiar por dia o transformaria em duas noites e '
              'mudaria retroativamente a disponibilidade de orçamentos '
              'multi-dia já gravados',
        );
        expect(spans.single.start, DateTime(2026, 11, 7, 18, 0));
        expect(spans.single.end, DateTime(2026, 11, 8, 2, 0));
      },
    );

    test('modo `continuous` explícito se comporta igual ao modo nulo', () {
      final base = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 8),
        startTime: '18:00',
        endTime: '02:00',
      );

      final withNullMode = EventDaySpanBuilder.build(base);
      final withExplicitMode = EventDaySpanBuilder.build(
        base.copyWith(dayTimesMode: EventDayTimesMode.continuous),
      );

      expect(withExplicitMode, equals(withNullMode));
    });

    test('evento de um dia sem horários usa 00:00 às 23:59', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(date: DateTime(2026, 11, 7)),
      );

      expect(spans, hasLength(1));
      expect(spans.single.start, DateTime(2026, 11, 7, 0, 0));
      expect(spans.single.end, DateTime(2026, 11, 7, 23, 59));
    });

    test('evento multi-dia sem horários vai de 00:00 do início a 23:59 do fim', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 9),
        ),
      );

      expect(spans, hasLength(1));
      expect(spans.single.start, DateTime(2026, 11, 7, 0, 0));
      expect(spans.single.end, DateTime(2026, 11, 9, 23, 59));
    });

    test('o horário de término é aplicado na DATA FINAL da faixa', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 9),
          startTime: '09:00',
          endTime: '18:00',
        ),
      );

      expect(spans.single.start, DateTime(2026, 11, 7, 9, 0));
      expect(
        spans.single.end,
        DateTime(2026, 11, 9, 18, 0),
        reason: 'o término pertence ao último dia, não ao primeiro',
      );
    });

    test('término IGUAL ao início vira a noite (janela, não intervalo vazio)', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          startTime: '22:00',
          endTime: '22:00',
        ),
      );

      expect(spans.single.start, DateTime(2026, 11, 7, 22, 0));
      expect(
        spans.single.end,
        DateTime(2026, 11, 8, 22, 0),
        reason: 'um intervalo vazio não ocuparia nada; a regra é 24h',
      );
    });

    test('endDate anterior a date é tratado como evento de um dia', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 5),
          startTime: '18:00',
          endTime: '02:00',
        ),
      );

      expect(spans, hasLength(1));
      expect(spans.single.start, DateTime(2026, 11, 7, 18, 0));
      expect(
        spans.single.end,
        DateTime(2026, 11, 8, 2, 0),
        reason: 'dado invertido é inválido e não pode virar período sem sentido',
      );
    });

    test('sem data não há intervalo', () {
      expect(EventDaySpanBuilder.build(QuoteEventSnapshot.empty), isEmpty);
      expect(
        EventDaySpanBuilder.build(
          const QuoteEventSnapshot(startTime: '10:00', endTime: '12:00'),
        ),
        isEmpty,
      );
    });

    test('horário malformado ou fora de faixa cai no fallback', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          startTime: '25:00',
          endTime: 'banana',
        ),
      );

      expect(spans.single.start, DateTime(2026, 11, 7, 0, 0));
      expect(spans.single.end, DateTime(2026, 11, 7, 23, 59));
    });

    test('horários próprios por dia são IGNORADOS no modo contínuo', () {
      final spans = EventDaySpanBuilder.build(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
          startTime: '18:00',
          endTime: '02:00',
          // Sem `dayTimesMode`: as linhas existem, mas não estão ativas.
          dayTimes: [
            QuoteEventDayTime(
              date: DateTime(2026, 11, 8),
              startTime: '09:00',
              endTime: '12:00',
            ),
          ],
        ),
      );

      expect(spans, hasLength(1));
      expect(spans.single.end, DateTime(2026, 11, 8, 2, 0));
    });
  });

  group('EventDaySpanBuilder — caminho POR DIA', () {
    QuoteEventSnapshot perDay({
      DateTime? date,
      DateTime? endDate,
      String? startTime,
      String? endTime,
      List<QuoteEventDayTime> dayTimes = const [],
    }) {
      return QuoteEventSnapshot(
        date: date ?? DateTime(2026, 11, 7),
        endDate: endDate,
        startTime: startTime,
        endTime: endTime,
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: dayTimes,
      );
    }

    test('mesmo horário em todos os dias: par global, ZERO linhas', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          endDate: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '18:00',
        ),
      );

      expect(
        spans,
        hasLength(2),
        reason:
            'é o caso do congresso: o operador informa o horário uma vez e '
            'ele vale para todos os dias, sem cadastrar uma linha por dia',
      );
      expect(spans[0].start, DateTime(2026, 11, 7, 9, 0));
      expect(spans[0].end, DateTime(2026, 11, 7, 18, 0));
      expect(spans[1].start, DateTime(2026, 11, 8, 9, 0));
      expect(spans[1].end, DateTime(2026, 11, 8, 18, 0));
    });

    test('sete dias uniformes rendem sete intervalos diários', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 13),
          startTime: '09:00',
          endTime: '18:00',
        ),
      );

      expect(spans, hasLength(7));
      expect(spans.first.start, DateTime(2026, 11, 7, 9, 0));
      expect(spans.last.end, DateTime(2026, 11, 13, 18, 0));
      for (final span in spans) {
        expect(span.end.difference(span.start), const Duration(hours: 9));
      }
    });

    test('quinze dias uniformes: nenhum dia é omitido', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          date: DateTime(2026, 11, 1),
          endDate: DateTime(2026, 11, 15),
          startTime: '08:00',
          endTime: '20:00',
        ),
      );

      expect(spans, hasLength(15));
      expect(spans[14].start, DateTime(2026, 11, 15, 8, 0));
    });

    test('horários independentes por dia (o exemplo do CP-3)', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          endDate: DateTime(2026, 11, 8),
          startTime: '07:00',
          endTime: '22:00',
          dayTimes: [
            QuoteEventDayTime(
              date: DateTime(2026, 11, 8),
              startTime: '10:00',
              endTime: '18:00',
            ),
          ],
        ),
      );

      expect(spans, hasLength(2));
      expect(spans[0].start, DateTime(2026, 11, 7, 7, 0));
      expect(spans[0].end, DateTime(2026, 11, 7, 22, 0));
      expect(spans[1].start, DateTime(2026, 11, 8, 10, 0));
      expect(
        spans[1].end,
        DateTime(2026, 11, 8, 18, 0),
        reason: 'o dia 08 tem horário próprio e não herda o global',
      );
    });

    test('herança POR CAMPO: a linha troca só o início', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          endDate: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '18:00',
          dayTimes: [
            QuoteEventDayTime(date: DateTime(2026, 11, 8), startTime: '14:00'),
          ],
        ),
      );

      expect(spans[1].start, DateTime(2026, 11, 8, 14, 0));
      expect(
        spans[1].end,
        DateTime(2026, 11, 8, 18, 0),
        reason: 'o término não foi informado, então segue o global',
      );
    });

    test('herança POR CAMPO: a linha troca só o término', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          endDate: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '18:00',
          dayTimes: [
            QuoteEventDayTime(date: DateTime(2026, 11, 8), endTime: '12:00'),
          ],
        ),
      );

      expect(spans[1].start, DateTime(2026, 11, 8, 9, 0));
      expect(spans[1].end, DateTime(2026, 11, 8, 12, 0));
    });

    test('linha de um dia que não está na faixa é ignorada', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          endDate: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '18:00',
          dayTimes: [
            QuoteEventDayTime(
              date: DateTime(2026, 12, 25),
              startTime: '01:00',
              endTime: '02:00',
            ),
          ],
        ),
      );

      expect(spans, hasLength(2));
      expect(spans[1].end, DateTime(2026, 11, 8, 18, 0));
    });

    test('virada da noite acontece POR DIA', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          endDate: DateTime(2026, 11, 8),
          startTime: '20:00',
          endTime: '02:00',
        ),
      );

      expect(spans, hasLength(2));
      expect(spans[0].start, DateTime(2026, 11, 7, 20, 0));
      expect(spans[0].end, DateTime(2026, 11, 8, 2, 0));
      expect(spans[1].start, DateTime(2026, 11, 8, 20, 0));
      expect(spans[1].end, DateTime(2026, 11, 9, 2, 0));
    });

    test('dia sem horário próprio e sem global nenhum cobre o dia inteiro', () {
      final spans = EventDaySpanBuilder.build(perDay());

      expect(spans, hasLength(1));
      expect(spans.single.start, DateTime(2026, 11, 7, 0, 0));
      expect(spans.single.end, DateTime(2026, 11, 7, 23, 59));
    });

    test('evento de um dia em modo por dia é idêntico ao contínuo', () {
      final snapshot = QuoteEventSnapshot(
        date: DateTime(2026, 11, 7),
        startTime: '09:00',
        endTime: '18:00',
      );

      expect(
        EventDaySpanBuilder.build(
          snapshot.copyWith(dayTimesMode: EventDayTimesMode.perDay),
        ),
        equals(EventDaySpanBuilder.build(snapshot)),
        reason: 'a regra 1 do CP-3: evento de um dia não muda de comportamento',
      );
    });

    test('sem data não há intervalo', () {
      expect(
        EventDaySpanBuilder.build(
          const QuoteEventSnapshot(dayTimesMode: EventDayTimesMode.perDay),
        ),
        isEmpty,
      );
    });

    test('faixa absurda é limitada em vez de girar indefinidamente', () {
      final spans = EventDaySpanBuilder.build(
        perDay(
          date: DateTime(2026, 1, 1),
          endDate: DateTime(2030, 1, 1),
          startTime: '09:00',
          endTime: '18:00',
        ),
      );

      expect(
        spans,
        hasLength(QuoteEventSnapshot.maxCoveredCivilDates),
        reason:
            'um endDate corrompido não pode transformar a disponibilidade '
            'num laço praticamente infinito',
      );
    });
  });

  group('EventDaySpan — objeto de valor', () {
    test('igualdade é por conteúdo', () {
      final start = DateTime(2026, 11, 7, 18, 0);
      final end = DateTime(2026, 11, 8, 2, 0);

      expect(
        EventDaySpan(start: start, end: end),
        equals(EventDaySpan(start: start, end: end)),
      );
      expect(
        EventDaySpan(start: start, end: end).hashCode,
        equals(EventDaySpan(start: start, end: end).hashCode),
      );
    });
  });

  group('EventDaySpanBuilder.parseTime', () {
    test('aceita HH:mm com uma ou duas casas na hora', () {
      expect(EventDaySpanBuilder.parseTime('7:05'), (hour: 7, minute: 5));
      expect(EventDaySpanBuilder.parseTime('07:05'), (hour: 7, minute: 5));
      expect(EventDaySpanBuilder.parseTime(' 23:59 '), (hour: 23, minute: 59));
    });

    test('recusa ausente, malformado e fora de faixa', () {
      expect(EventDaySpanBuilder.parseTime(null), isNull);
      expect(EventDaySpanBuilder.parseTime(''), isNull);
      expect(EventDaySpanBuilder.parseTime('24:00'), isNull);
      expect(EventDaySpanBuilder.parseTime('12:60'), isNull);
      expect(EventDaySpanBuilder.parseTime('12h30'), isNull);
    });
  });

  // CP-3.5 — a porta por primitivos existe para o CONTRATO, cujo snapshot
  // espelha os mesmos campos em outro modelo. Ela só é segura se desembocar
  // exatamente no mesmo miolo: se as duas entradas divergirem, o orçamento e o
  // contrato passam a contar histórias diferentes sobre o mesmo evento.
  group('buildFrom — equivalência com build', () {
    List<EventDaySpan> viaFrom(QuoteEventSnapshot event) {
      return EventDaySpanBuilder.buildFrom(
        date: event.date,
        endDate: event.endDate,
        startTime: event.startTime,
        endTime: event.endTime,
        perDay: event.dayTimesMode == EventDayTimesMode.perDay,
        dayTimes: [
          for (final dayTime in event.dayTimes)
            (
              date: dayTime.date,
              startTime: dayTime.startTime,
              endTime: dayTime.endTime,
            ),
        ],
      );
    }

    void expectSameAsBuild(QuoteEventSnapshot event) {
      expect(viaFrom(event), EventDaySpanBuilder.build(event));
    }

    test('contínuo de um dia', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          startTime: '19:00',
          endTime: '23:00',
        ),
      );
    });

    test('contínuo multi-dia que vira a noite — a regressão do CP-3', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
          startTime: '18:00',
          endTime: '02:00',
        ),
      );
    });

    test('por dia sem nenhum ajuste', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 9),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
        ),
      );
    });

    test('por dia com ajustes, herança parcial e virada da meia-noite', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 9),
          startTime: '22:00',
          endTime: '02:00',
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [
            QuoteEventDayTime(date: DateTime(2026, 11, 8), startTime: '10:00'),
            QuoteEventDayTime(
              date: DateTime(2026, 11, 9),
              endTime: '23:00',
            ),
          ],
        ),
      );
    });

    test('linha fora da faixa é ignorada pelas duas entradas', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 7),
          endDate: DateTime(2026, 11, 8),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [
            QuoteEventDayTime(
              date: DateTime(2026, 12, 25),
              startTime: '10:00',
            ),
          ],
        ),
      );
    });

    test('sem data as duas devolvem vazio', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          startTime: '09:00',
          dayTimesMode: EventDayTimesMode.perDay,
        ),
      );
    });

    test('faixa invertida não enumera nem estoura', () {
      expectSameAsBuild(
        QuoteEventSnapshot(
          date: DateTime(2026, 11, 9),
          endDate: DateTime(2026, 11, 7),
          startTime: '09:00',
          endTime: '18:00',
          dayTimesMode: EventDayTimesMode.perDay,
        ),
      );
    });

    test('coveredCivilDates por primitivos cobre a mesma faixa', () {
      final days = EventDaySpanBuilder.coveredCivilDates(
        date: DateTime(2026, 11, 7, 15),
        endDate: DateTime(2026, 11, 9, 3),
      );

      expect(days, [
        DateTime(2026, 11, 7),
        DateTime(2026, 11, 8),
        DateTime(2026, 11, 9),
      ]);
    });
  });
}
