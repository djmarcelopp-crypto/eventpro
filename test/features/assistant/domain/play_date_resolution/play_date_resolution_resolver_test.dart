import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';

void main() {
  final fixedNow = DateTime(2026, 8, 23, 10, 30); // Sunday.
  DateTime clock() => fixedNow;

  group('LocalPlayDateResolver', () {
    test('resolves "amanhã" to a single concrete date', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Como está minha agenda amanhã?');

      expect(resolution.kind, PlayDateResolutionKind.single);
      expect(resolution.dateFrom, DateTime(2026, 8, 24));
      expect(resolution.dateTo, DateTime(2026, 8, 24));
      expect(resolution.resolved, isTrue);
      expect(resolution.toFields()['dateFrom'], '2026-08-24');
    });

    test('resolves "hoje" to the current day', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Tenho eventos hoje?');

      expect(resolution.kind, PlayDateResolutionKind.single);
      expect(resolution.dateFrom, DateTime(2026, 8, 23));
    });

    test('resolves "ontem" to the previous day', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('O que aconteceu ontem?');

      expect(resolution.kind, PlayDateResolutionKind.single);
      expect(resolution.dateFrom, DateTime(2026, 8, 22));
    });

    test('resolves a weekday name to the next occurrence', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      // Sunday 23 Aug 2026 → next Friday is 28 Aug 2026.
      final resolution = resolver.resolve('Quais eventos tenho sexta?');

      expect(resolution.kind, PlayDateResolutionKind.single);
      expect(resolution.dateFrom, DateTime(2026, 8, 28));
    });

    test('resolves an absolute DD/MM/AAAA date', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve(
        'O evento de 15/09/2026 está pronto?',
      );

      expect(resolution.kind, PlayDateResolutionKind.single);
      expect(resolution.dateFrom, DateTime(2026, 9, 15));
    });

    test('resolves "próxima semana" to a 7-day window starting Monday', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Como está a próxima semana?');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 8, 24)); // Monday.
      expect(resolution.dateTo, DateTime(2026, 8, 30)); // Sunday.
      expect(resolution.toFields()['dateFrom'], '2026-08-24');
      expect(resolution.toFields()['dateTo'], '2026-08-30');
    });

    test('resolves "fim de semana" to Saturday-Sunday window', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Estou livre no fim de semana?');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 8, 29)); // Saturday.
      expect(resolution.dateTo, DateTime(2026, 8, 30)); // Sunday.
    });

    test('resolves "este mês" to the full current month window', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Resumo do este mês');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 8, 1));
      expect(resolution.dateTo, DateTime(2026, 8, 31));
    });

    test('resolves "mês que vem" to the full next month window', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Mês que vem tem algo crítico?');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 9, 1));
      expect(resolution.dateTo, DateTime(2026, 9, 30));
    });

    test('C5.9 resolves "próximo mês" to the full next month window', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Qual a agenda do próximo mês?');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 9, 1));
      expect(resolution.dateTo, DateTime(2026, 9, 30));
      expect(resolution.label, 'próximo mês');
    });

    test('C5.9 resolves "esta semana" to the current Monday-Sunday window', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      // Sunday 23 Aug 2026 → current week is Mon 17 to Sun 23.
      final resolution = resolver.resolve(
        'Como está minha agenda esta semana?',
      );

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 8, 17));
      expect(resolution.dateTo, DateTime(2026, 8, 23));
      expect(resolution.label, 'esta semana');
      expect(resolution.toFields()['dateFrom'], '2026-08-17');
      expect(resolution.toFields()['dateTo'], '2026-08-23');
    });

    test('C5.9 resolves "próximo evento" to an open window from today', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Qual é meu próximo evento?');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 8, 23));
      expect(resolution.dateTo, isNull);
      expect(resolution.label, 'próximo evento');
      expect(resolution.resolved, isTrue);
    });

    test('builds a window when two distinct dates appear', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Entre 25/08 e 27/08?');

      expect(resolution.kind, PlayDateResolutionKind.window);
      expect(resolution.dateFrom, DateTime(2026, 8, 25));
      expect(resolution.dateTo, DateTime(2026, 8, 27));
    });

    test('returns none when there is no date reference', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Qual cliente precisa de atenção?');

      expect(resolution.kind, PlayDateResolutionKind.none);
      expect(resolution.resolved, isFalse);
      expect(resolution.toFields(), isEmpty);
    });

    test('resolved resolution never persists nor alters ERP', () {
      final resolver = LocalPlayDateResolver(clock: clock);
      final resolution = resolver.resolve('Amanhã é dia de montagem?');
      final map = resolution.toDeterministicMap();

      expect(map['persists'], false);
      expect(map['altersErp'], false);
      expect(map['executesActions'], false);
      expect(map['resolved'], true);
    });
  });
}
