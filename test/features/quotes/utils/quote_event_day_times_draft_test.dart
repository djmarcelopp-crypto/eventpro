// CP-3.3 (v36) — o estado de EDIÇÃO dos horários por dia.
//
// Estes testes cobrem as regras que o formulário aplica em silêncio, e é
// exatamente aí que ele erra sem ninguém notar: um evento de um dia que grava
// modo, um contínuo que grava linhas que o motor ignora, um dia fora da faixa
// que sobrevive no banco. Nenhuma dessas coisas aparece na tela — todas
// aparecem no dado gravado, e por isso são testadas na camada pura.
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/utils/quote_event_day_times_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day7 = DateTime(2026, 11, 7);
  final day8 = DateTime(2026, 11, 8);
  final day9 = DateTime(2026, 11, 9);
  final covered = [day7, day8, day9];

  QuoteEventDayTime row(DateTime date, {String? start, String? end}) {
    return QuoteEventDayTime(date: date, startTime: start, endTime: end);
  }

  group('fromSnapshot — leitura do estado de edição', () {
    test('orçamento anterior à v36 (sem modo) abre como contínuo', () {
      final draft = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(date: day7, endDate: day9),
      );

      expect(draft.choice, QuoteEventDayTimesChoice.continuous);
      expect(draft.overrides, isEmpty);
      expect(draft.showsDayRows, isFalse);
    });

    test('um dia só abre como contínuo: não há escolha a fazer', () {
      final draft = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(date: day7),
      );

      expect(draft.choice, QuoteEventDayTimesChoice.continuous);
    });

    test('por dia SEM linhas abre como "mesmo horário todos os dias"', () {
      final draft = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(
          date: day7,
          endDate: day9,
          dayTimesMode: EventDayTimesMode.perDay,
        ),
      );

      expect(
        draft.choice,
        QuoteEventDayTimesChoice.sameEveryDay,
        reason:
            'as duas escolhas persistem idênticas (por dia + zero linhas), e o '
            'estado carregado precisa ser determinístico para a tela não '
            'oscilar entre elas a cada gravação',
      );
    });

    test('por dia COM linhas abre como horário por dia, com os overrides', () {
      final draft = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(
          date: day7,
          endDate: day9,
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [row(day8, start: '10:00', end: '16:00')],
        ),
      );

      expect(draft.choice, QuoteEventDayTimesChoice.perDay);
      expect(draft.showsDayRows, isTrue);
      expect(draft.overrideFor(day8)?.startTime, '10:00');
      expect(draft.overrideFor(day7), isNull);
    });

    test('linhas em modo CONTÍNUO são ignoradas na leitura', () {
      final draft = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(
          date: day7,
          endDate: day9,
          dayTimes: [row(day8, start: '10:00', end: '16:00')],
        ),
      );

      expect(
        draft.choice,
        QuoteEventDayTimesChoice.continuous,
        reason: 'o modo contínuo ignora as linhas; carregá-las seria dado morto',
      );
      expect(draft.overrides, isEmpty);
    });

    test('a chave do dia é civil, não a identidade do DateTime', () {
      final draft = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(
          date: day7,
          endDate: day9,
          dayTimesMode: EventDayTimesMode.perDay,
          dayTimes: [row(DateTime(2026, 11, 8, 23, 59), start: '10:00')],
        ),
      );

      expect(
        draft.overrideFor(day8)?.startTime,
        '10:00',
        reason:
            'a data lida do banco pode carregar hora; o dia é o mesmo dia '
            'civil',
      );
    });
  });

  group('withChoice — troca de escolha', () {
    test('trocar para a mesma escolha devolve a MESMA instância', () {
      const draft = QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.sameEveryDay,
      );

      expect(
        identical(draft.withChoice(QuoteEventDayTimesChoice.sameEveryDay), draft),
        isTrue,
      );
    });

    test('sair de horário por dia PRESERVA os overrides na memória', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00');

      final same = draft.withChoice(QuoteEventDayTimesChoice.sameEveryDay);

      expect(
        same.overrideFor(day8)?.startTime,
        '10:00',
        reason:
            'descartar aqui faria um toque acidental apagar a programação de '
            'um congresso, e voltar atrás não teria desfazer',
      );
      expect(same.showsDayRows, isFalse);
    });

    test('voltar de "mesmo horário" para por dia restaura o que havia', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00');

      final roundTrip = draft
          .withChoice(QuoteEventDayTimesChoice.sameEveryDay)
          .withChoice(QuoteEventDayTimesChoice.perDay);

      expect(roundTrip.overrideFor(day8)?.startTime, '10:00');
      expect(roundTrip.showsDayRows, isTrue);
    });
  });

  group('setStartTime / setEndTime — overrides por campo', () {
    test('ajustar um dia promove a escolha para horário por dia', () {
      const draft = QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.sameEveryDay,
      );

      final updated = draft.setStartTime(day8, '10:00');

      expect(updated.choice, QuoteEventDayTimesChoice.perDay);
    });

    test('herança é POR CAMPO: trocar só o início mantém o fim', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00');

      expect(draft.overrideFor(day8)?.startTime, '10:00');
      expect(
        draft.overrideFor(day8)?.endTime,
        isNull,
        reason: 'null significa "herda o término global do evento"',
      );
    });

    test('limpar um campo mantém o outro', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00').setEndTime(day8, '16:00');

      final cleared = draft.setStartTime(day8, null);

      expect(cleared.overrideFor(day8)?.startTime, isNull);
      expect(cleared.overrideFor(day8)?.endTime, '16:00');
    });

    test('limpar os DOIS campos remove a linha (não cria linha vazia)', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00').setEndTime(day8, '16:00');

      final cleared = draft.setEndTime(day8, null).setStartTime(day8, null);

      expect(
        cleared.overrides,
        isEmpty,
        reason:
            'uma linha sem nenhum horário é o mesmo que não existir — é a '
            'definição do modelo, e é o que faz "mesmo horário em todos os '
            'dias" custar zero linhas',
      );
      expect(cleared.hasOverrideFor(day8), isFalse);
    });

    test('overrideCountFor conta só os dias da faixa', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00').setStartTime(DateTime(2026, 12, 25), '09:00');

      expect(draft.overrideCountFor(covered), 1);
      expect(draft.overrideCountFor([day7]), 0);
    });
  });

  group('toSnapshotValues — o que vai para o banco', () {
    test('contínuo grava modo nulo e ZERO linhas', () {
      final values = QuoteEventDayTimesDraft.continuous.toSnapshotValues(
        coveredDays: covered,
      );

      expect(values.mode, isNull);
      expect(values.dayTimes, isEmpty);
    });

    test('contínuo grava modo nulo mesmo se houver overrides na memória', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00').withChoice(
        QuoteEventDayTimesChoice.continuous,
      );

      final values = draft.toSnapshotValues(coveredDays: covered);

      expect(
        values.mode,
        isNull,
        reason: 'o motor ignora as linhas em modo contínuo: não podem ir',
      );
      expect(values.dayTimes, isEmpty);
    });

    test('"mesmo horário todos os dias" grava por dia e ZERO linhas', () {
      final values = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.sameEveryDay,
      ).toSnapshotValues(coveredDays: covered);

      expect(
        values.mode,
        EventDayTimesMode.perDay,
        reason:
            'é o que faz as noites entre os dias ficarem livres, em vez do '
            'bloco contínuo de ponta a ponta',
      );
      expect(values.dayTimes, isEmpty);
    });

    test('"mesmo horário" ignora overrides antigos ao gravar', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00').withChoice(
        QuoteEventDayTimesChoice.sameEveryDay,
      );

      final values = draft.toSnapshotValues(coveredDays: covered);

      expect(values.dayTimes, isEmpty);
    });

    test('horário por dia grava SÓ os dias ajustados, na ordem da faixa', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day9, '09:00').setStartTime(day7, '07:00');

      final values = draft.toSnapshotValues(coveredDays: covered);

      expect(values.mode, EventDayTimesMode.perDay);
      expect(
        values.dayTimes.map((dayTime) => dayTime.date),
        [day7, day9],
        reason: 'a ordem segue os dias abrangidos, não a ordem de digitação',
      );
    });

    test('a data gravada é normalizada para o dia civil da faixa', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(DateTime(2026, 11, 8), '10:00');

      final values = draft.toSnapshotValues(
        coveredDays: [DateTime(2026, 11, 8)],
      );

      // Um dia só: normaliza para contínuo, e nada é gravado.
      expect(values.mode, isNull);
      expect(values.dayTimes, isEmpty);
    });

    test('EVENTO DE UM DIA: modo e linhas são normalizados para o legado', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day7, '10:00');

      final values = draft.toSnapshotValues(coveredDays: [day7]);

      expect(
        values.mode,
        isNull,
        reason:
            'por dia em um único dia produz o mesmo intervalo que o contínuo; '
            'gravar o modo seria ruído — e é o que mantém abrir e salvar um '
            'orçamento de um dia idêntico ao de antes da v36',
      );
      expect(values.dayTimes, isEmpty);
    });

    test('dia FORA da faixa não é gravado, mas sobrevive na memória', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day7, '07:00').setStartTime(day9, '09:00');

      // A faixa encolheu para dois dias.
      final values = draft.toSnapshotValues(coveredDays: [day7, day8]);

      expect(
        values.dayTimes.map((dayTime) => dayTime.date),
        [day7],
        reason: 'linha órfã não pode ser persistida',
      );
      expect(
        draft.overrideFor(day9)?.startTime,
        '09:00',
        reason:
            'e não pode ter sido apagada: encolher a faixa e reexpandir não '
            'pode destruir o que o operador digitou',
      );
    });

    test('reaquecer a faixa traz o dia de volta na gravação', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day9, '09:00');

      final shrunk = draft.toSnapshotValues(coveredDays: [day7, day8]);
      final restored = draft.toSnapshotValues(coveredDays: covered);

      expect(shrunk.dayTimes, isEmpty);
      expect(restored.dayTimes.map((dayTime) => dayTime.date), [day9]);
    });

    test('sem data não há dias abrangidos: nada é gravado', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00');

      final values = draft.toSnapshotValues(coveredDays: const []);

      expect(values.mode, isNull);
      expect(values.dayTimes, isEmpty);
    });

    test('a lista devolvida é imutável', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00');

      final values = draft.toSnapshotValues(coveredDays: covered);

      expect(
        () => values.dayTimes.add(row(day9, start: '09:00')),
        throwsUnsupportedError,
      );
    });
  });

  group('round trip — gravar e reler não muda o que se vê', () {
    test('por dia com linhas volta idêntico', () {
      final draft = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.perDay,
      ).setStartTime(day8, '10:00').setEndTime(day8, '16:00');

      final values = draft.toSnapshotValues(coveredDays: covered);
      final reloaded = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(
          date: day7,
          endDate: day9,
          dayTimesMode: values.mode,
          dayTimes: values.dayTimes,
        ),
      );

      expect(reloaded.choice, draft.choice);
      expect(reloaded.overrideFor(day8)?.startTime, '10:00');
      expect(reloaded.overrideFor(day8)?.endTime, '16:00');
    });

    test('"mesmo horário" volta como "mesmo horário" (sem oscilar)', () {
      final values = const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.sameEveryDay,
      ).toSnapshotValues(coveredDays: covered);

      final reloaded = QuoteEventDayTimesDraft.fromSnapshot(
        QuoteEventSnapshot(
          date: day7,
          endDate: day9,
          dayTimesMode: values.mode,
          dayTimes: values.dayTimes,
        ),
      );

      expect(reloaded.choice, QuoteEventDayTimesChoice.sameEveryDay);
    });
  });
}
