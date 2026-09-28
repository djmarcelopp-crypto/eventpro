import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';

void main() {
  group('QuoteEventSnapshot', () {
    test('empty possui campos opcionais nulos', () {
      const snapshot = QuoteEventSnapshot.empty;

      expect(snapshot.name, isNull);
      expect(snapshot.type, isNull);
      expect(snapshot.date, isNull);
      expect(snapshot.guestCount, isNull);
    });

    test('aceita dados essenciais do evento', () {
      const snapshot = QuoteEventSnapshot(
        name: 'Casamento Ana e João',
        type: 'Casamento',
        guestCount: 200,
        venueName: 'Espaço Garden',
      );

      expect(snapshot.name, 'Casamento Ana e João');
      expect(snapshot.guestCount, 200);
      expect(snapshot.venueName, 'Espaço Garden');
    });

    test('honoreeName é opcional e nasce nulo', () {
      const snapshot = QuoteEventSnapshot.empty;

      expect(snapshot.honoreeName, isNull);
    });

    test('aceita o nome do homenageado', () {
      const snapshot = QuoteEventSnapshot(
        name: '15 Anos',
        type: 'Baile de Debutantes',
        honoreeName: 'Maria Vitória',
      );

      expect(snapshot.honoreeName, 'Maria Vitória');
    });

    group('copyWith', () {
      test('preserva os campos não informados', () {
        const original = QuoteEventSnapshot(
          name: '15 Anos',
          type: 'Baile de Debutantes',
          venueName: 'CAS Celebra',
          guestCount: 200,
          honoreeName: 'Maria Vitória',
        );

        final updated = original.copyWith(venueName: 'Espaço Aurora');

        expect(updated.venueName, 'Espaço Aurora');
        expect(updated.name, '15 Anos');
        expect(updated.type, 'Baile de Debutantes');
        expect(updated.guestCount, 200);
        expect(updated.honoreeName, 'Maria Vitória');
      });

      test('altera o honoreeName mantendo o restante', () {
        const original = QuoteEventSnapshot(
          name: '15 Anos',
          honoreeName: 'Maria Vitoria',
        );

        final updated = original.copyWith(honoreeName: 'Maria Vitória');

        expect(updated.honoreeName, 'Maria Vitória');
        expect(updated.name, '15 Anos');
      });

      test('clearHonoreeName volta o campo para null', () {
        const original = QuoteEventSnapshot(honoreeName: 'Maria Vitória');

        final cleared = original.copyWith(clearHonoreeName: true);

        expect(cleared.honoreeName, isNull);
      });

      test('clearGuestCount volta o campo para null', () {
        const original = QuoteEventSnapshot(guestCount: 200);

        expect(original.copyWith(clearGuestCount: true).guestCount, isNull);
      });
    });
  });
}
