import 'package:eventpro/features/operations/utils/operational_lot_date_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('OperationalLotDateFormatter', () {
    // As datas são construídas em hora LOCAL de propósito para que `toLocal()`
    // seja identidade, tornando o texto esperado determinístico independente do
    // fuso da máquina que roda a suíte.
    final start = DateTime(2026, 11, 7);
    final end = DateTime(2026, 11, 8);

    group('formatRange', () {
      test('null start has no date to show', () {
        expect(OperationalLotDateFormatter.formatRange(null, null), isNull);
      });

      test('null end renders the single date of a one-day event', () {
        expect(
          OperationalLotDateFormatter.formatRange(start, null),
          '07/11/2026',
        );
      });

      test('an end on a different day renders the range', () {
        expect(
          OperationalLotDateFormatter.formatRange(start, end),
          '07/11/2026 a 08/11/2026',
        );
      });

      test('an end on the same civil day collapses to a single date', () {
        expect(
          OperationalLotDateFormatter.formatRange(
            start,
            DateTime(2026, 11, 7, 23, 30),
          ),
          '07/11/2026',
          reason:
              'data final no mesmo dia não é faixa: o lote não pode repetir '
              'dois dias que na verdade são um só',
        );
      });

      test('a same-day range of an inverted record collapses too', () {
        // `end` anterior a `start` é dado inválido — o formulário bloqueia e a
        // UI nunca o produz. Ainda assim o formatter não imprime faixa
        // invertida: colapsa para a data inicial, mesma decisão conservadora de
        // `QuoteEventSnapshot.endCivilDate`.
        expect(
          OperationalLotDateFormatter.formatRange(
            DateTime(2026, 11, 8),
            DateTime(2026, 11, 7),
          ),
          '08/11/2026',
        );
      });

      test('spans month and year boundaries', () {
        expect(
          OperationalLotDateFormatter.formatRange(
            DateTime(2026, 11, 30),
            DateTime(2026, 12, 1),
          ),
          '30/11/2026 a 01/12/2026',
        );
        expect(
          OperationalLotDateFormatter.formatRange(
            DateTime(2026, 12, 31),
            DateTime(2027, 1, 1),
          ),
          '31/12/2026 a 01/01/2027',
        );
      });

      test('zero-pads day and month to DD/MM/AAAA', () {
        expect(
          OperationalLotDateFormatter.formatRange(
            DateTime(2026, 1, 5),
            DateTime(2026, 2, 9),
          ),
          '05/01/2026 a 09/02/2026',
        );
      });
    });

    group('eventDateOf', () {
      test('single-day lot renders one date (pre-v35 behavior)', () {
        expect(
          OperationalLotDateFormatter.eventDateOf(
            buildOperationalLot(
              eventDate: DateTime(2026, 11, 7),
              eventEndDate: null,
            ),
          ),
          '07/11/2026',
        );
      });

      test('multi-day lot renders the range', () {
        expect(
          OperationalLotDateFormatter.eventDateOf(
            buildOperationalLot(
              eventDate: DateTime(2026, 11, 7),
              eventEndDate: DateTime(2026, 11, 8),
            ),
          ),
          '07/11/2026 a 08/11/2026',
        );
      });
    });
  });
}
