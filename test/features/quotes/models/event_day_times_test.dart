// CP-3 (v36) — o vocabulário de horários por dia.
//
// Cobre as duas decisões que sustentam a compatibilidade com o parque
// instalado:
// 1. "contínuo" tem UMA representação no banco (`NULL`), e um valor
//    desconhecido vindo de uma versão futura NUNCA quebra a leitura;
// 2. `dayTimes` é uma coleção de valor — igualdade por conteúdo, não por
//    identidade, porque duas leituras do mesmo registro não são a mesma lista.
import 'package:eventpro/features/contracts/models/contract_event_day_time.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';
import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventDayTimesMode — representação no banco', () {
    test('contínuo é persistido como NULL, nunca como string', () {
      expect(
        EventDayTimesMode.toStorageName(null),
        isNull,
        reason: 'ausência de valor é o estado de todo registro anterior à v36',
      );
      expect(
        EventDayTimesMode.toStorageName(EventDayTimesMode.continuous),
        isNull,
        reason:
            'normalizar `continuous` para NULL garante uma única '
            'representação: dois modos distintos para o mesmo estado fariam '
            'testes e comparações divergirem',
      );
    });

    test('por dia é persistido pelo storageName estável', () {
      expect(
        EventDayTimesMode.toStorageName(EventDayTimesMode.perDay),
        'per_day',
      );
    });

    test('leitura: NULL vira null, que significa contínuo', () {
      expect(EventDayTimesMode.fromStorageName(null), isNull);
    });

    test('leitura: valores conhecidos são reconhecidos', () {
      expect(
        EventDayTimesMode.fromStorageName('per_day'),
        EventDayTimesMode.perDay,
      );
      expect(
        EventDayTimesMode.fromStorageName('continuous'),
        EventDayTimesMode.continuous,
      );
    });

    test('leitura: valor desconhecido cai em null (contínuo) sem quebrar', () {
      expect(
        EventDayTimesMode.fromStorageName('per_week_someday'),
        isNull,
        reason:
            'um modo novo de uma versão futura do app não pode impedir a '
            'abertura do banco; o conservador é o comportamento de sempre',
      );
    });
  });

  group('QuoteEventDayTime — objeto de valor', () {
    test('igualdade é por conteúdo', () {
      final a = QuoteEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
        endTime: '18:00',
      );
      final b = QuoteEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
        endTime: '18:00',
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('horário nulo é diferente de horário preenchido', () {
      final withTimes = QuoteEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
      );
      final withoutTimes = QuoteEventDayTime(date: DateTime(2026, 11, 8));

      expect(withTimes, isNot(equals(withoutTimes)));
    });

    test('copyWith permite limpar um horário sem apagar o outro', () {
      final original = QuoteEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
        endTime: '18:00',
      );

      final cleared = original.copyWith(clearStartTime: true);

      expect(cleared.startTime, isNull);
      expect(
        cleared.endTime,
        '18:00',
        reason:
            'a limpeza é por campo: apagar o início de um dia não pode '
            'arrastar o término junto',
      );
      expect(cleared.date, original.date);
    });
  });

  group('ContractEventDayTime — objeto de valor', () {
    test('igualdade é por conteúdo', () {
      final a = ContractEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
        endTime: '18:00',
      );
      final b = ContractEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
        endTime: '18:00',
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('copyWith permite limpar um horário sem apagar o outro', () {
      final original = ContractEventDayTime(
        date: DateTime(2026, 11, 8),
        startTime: '10:00',
        endTime: '18:00',
      );

      final cleared = original.copyWith(clearEndTime: true);

      expect(cleared.startTime, '10:00');
      expect(cleared.endTime, isNull);
    });
  });

  group('QuoteEventSnapshot — horários por dia', () {
    test('snapshot padrão não tem modo nem dias (contínuo, legado)', () {
      const snapshot = QuoteEventSnapshot();

      expect(snapshot.dayTimesMode, isNull);
      expect(snapshot.dayTimes, isEmpty);
      expect(
        snapshot.usesPerDayTimes,
        isFalse,
        reason: 'o default precisa reproduzir o orçamento de antes da v36',
      );
    });

    test('usesPerDayTimes reflete o modo', () {
      const perDay = QuoteEventSnapshot(
        dayTimesMode: EventDayTimesMode.perDay,
      );
      const continuous = QuoteEventSnapshot(
        dayTimesMode: EventDayTimesMode.continuous,
      );

      expect(perDay.usesPerDayTimes, isTrue);
      expect(continuous.usesPerDayTimes, isFalse);
    });

    test('copyWith carrega modo e dias', () {
      final updated = const QuoteEventSnapshot().copyWith(
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [
          QuoteEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '18:00',
          ),
        ],
      );

      expect(updated.dayTimesMode, EventDayTimesMode.perDay);
      expect(updated.dayTimes, hasLength(1));
    });

    test('clearDayTimesMode e clearDayTimes voltam ao estado legado', () {
      final withDayTimes = QuoteEventSnapshot(
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [
          QuoteEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '18:00',
          ),
        ],
      );

      final cleared = withDayTimes.copyWith(
        clearDayTimesMode: true,
        clearDayTimes: true,
      );

      expect(cleared.dayTimesMode, isNull);
      expect(cleared.dayTimes, isEmpty);
    });

    test('copyWith sem argumentos preserva os dias existentes', () {
      final original = QuoteEventSnapshot(
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [
          QuoteEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '18:00',
          ),
        ],
      );

      final copied = original.copyWith(name: 'Congresso');

      expect(copied.dayTimes, equals(original.dayTimes));
      expect(copied.dayTimesMode, EventDayTimesMode.perDay);
    });
  });

  group('ContractEventSnapshot — horários por dia congelados', () {
    ContractEventSnapshot build({
      EventDayTimesMode? mode,
      List<ContractEventDayTime> dayTimes = const [],
    }) {
      return ContractEventSnapshot(
        contractId: 'contract-1',
        date: DateTime(2026, 11, 7),
        endDate: DateTime(2026, 11, 9),
        startTime: '09:00',
        endTime: '18:00',
        dayTimesMode: mode,
        dayTimes: dayTimes,
        frozenAt: DateTime(2026, 9, 30),
      );
    }

    test('padrão não tem modo nem dias — o estado de toda fotografia pré-v36', () {
      final snapshot = build();

      expect(snapshot.dayTimesMode, isNull);
      expect(snapshot.dayTimes, isEmpty);
    });

    test('igualdade compara os dias por CONTEÚDO, não por identidade', () {
      final dayTimes = [
        ContractEventDayTime(
          date: DateTime(2026, 11, 8),
          startTime: '10:00',
          endTime: '18:00',
        ),
      ];

      // Duas listas distintas com o mesmo conteúdo: é o que acontece quando o
      // mesmo contrato é lido duas vezes do banco.
      final first = build(
        mode: EventDayTimesMode.perDay,
        dayTimes: [...dayTimes],
      );
      final second = build(
        mode: EventDayTimesMode.perDay,
        dayTimes: [...dayTimes],
      );

      expect(first, equals(second));
      expect(first.hashCode, equals(second.hashCode));
    });

    test('um dia diferente torna as fotografias diferentes', () {
      final first = build(
        mode: EventDayTimesMode.perDay,
        dayTimes: [
          ContractEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '18:00',
          ),
        ],
      );
      final second = build(
        mode: EventDayTimesMode.perDay,
        dayTimes: [
          ContractEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '11:00',
            endTime: '18:00',
          ),
        ],
      );

      expect(first, isNot(equals(second)));
    });

    test('quantidade de dias diferentes torna as fotografias diferentes', () {
      final oneDay = build(
        mode: EventDayTimesMode.perDay,
        dayTimes: [
          ContractEventDayTime(date: DateTime(2026, 11, 8)),
        ],
      );
      final twoDays = build(
        mode: EventDayTimesMode.perDay,
        dayTimes: [
          ContractEventDayTime(date: DateTime(2026, 11, 8)),
          ContractEventDayTime(date: DateTime(2026, 11, 9)),
        ],
      );

      expect(oneDay, isNot(equals(twoDays)));
    });

    test('copyWith carrega e limpa modo e dias', () {
      final withDayTimes = build().copyWith(
        dayTimesMode: EventDayTimesMode.perDay,
        dayTimes: [
          ContractEventDayTime(
            date: DateTime(2026, 11, 8),
            startTime: '10:00',
            endTime: '18:00',
          ),
        ],
      );

      expect(withDayTimes.dayTimesMode, EventDayTimesMode.perDay);
      expect(withDayTimes.dayTimes, hasLength(1));

      final cleared = withDayTimes.copyWith(
        clearDayTimesMode: true,
        clearDayTimes: true,
      );

      expect(cleared.dayTimesMode, isNull);
      expect(cleared.dayTimes, isEmpty);
    });
  });
}
