import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/quotes/utils/quote_date_formatter.dart';
import 'package:eventpro/features/quotes/utils/quote_form_validators.dart';

void main() {
  group('QuoteFormValidators', () {
    test('rejeita validade anterior à data atual', () {
      final today = DateTime(2026, 7, 13, 15, 30);
      final yesterday = DateTime(2026, 7, 12);

      expect(
        QuoteFormValidators.validateValidUntil(yesterday, today),
        'A validade não pode ser anterior à data atual',
      );
    });

    test('aceita validade na data atual ignorando horário', () {
      final todayMorning = DateTime(2026, 7, 13, 8);
      final todayEvening = DateTime(2026, 7, 13, 22, 45);

      expect(
        QuoteFormValidators.validateValidUntil(todayEvening, todayMorning),
        isNull,
      );
    });

    test('aceita validade futura', () {
      final today = DateTime(2026, 7, 13);
      final future = QuoteDateFormatter.addDays(today, 7);

      expect(QuoteFormValidators.validateValidUntil(future, today), isNull);
    });
  });

  // CP-1 (v34) — data final do evento.
  group('validateEventEndDate', () {
    test('aceita data final posterior à inicial', () {
      expect(
        QuoteFormValidators.validateEventEndDate(
          DateTime(2026, 11, 7),
          DateTime(2026, 11, 8),
        ),
        isNull,
      );
    });

    test('aceita data final igual à inicial (evento de um dia)', () {
      expect(
        QuoteFormValidators.validateEventEndDate(
          DateTime(2026, 11, 7),
          DateTime(2026, 11, 7),
        ),
        isNull,
      );
    });

    test('recusa data final anterior à inicial', () {
      expect(
        QuoteFormValidators.validateEventEndDate(
          DateTime(2026, 11, 8),
          DateTime(2026, 11, 7),
        ),
        'A data final não pode ser anterior à data inicial',
      );
    });

    test('ignora horário: mesmo dia em horas diferentes é válido', () {
      expect(
        QuoteFormValidators.validateEventEndDate(
          DateTime(2026, 11, 7, 8),
          DateTime(2026, 11, 7, 23, 45),
        ),
        isNull,
      );
    });

    test('sem data inicial ou sem data final não é erro', () {
      expect(
        QuoteFormValidators.validateEventEndDate(
          null,
          DateTime(2026, 11, 7),
        ),
        isNull,
      );
      expect(
        QuoteFormValidators.validateEventEndDate(
          DateTime(2026, 11, 7),
          null,
        ),
        isNull,
      );
      expect(QuoteFormValidators.validateEventEndDate(null, null), isNull);
    });
  });
}
