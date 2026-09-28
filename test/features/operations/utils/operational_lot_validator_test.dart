import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/utils/operational_lot_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OperationalLotValidator.validateFields', () {
    test('accepts a complete valid lot', () {
      final result = OperationalLotValidator.validateFields(
        quoteId: 'quote-1',
        number: 'LOT-2026-0001',
        status: OperationalLotStatus.planned,
        eventName: 'Casamento',
        clientName: 'Ana',
        venueName: 'Villa',
        responsibleTeamMemberId: 'tm-1',
      );

      expect(result.isValid, isTrue);
    });

    test('rejects missing required fields', () {
      final result = OperationalLotValidator.validateFields();

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(OperationalLotValidator.quoteRequiredError),
      );
      expect(
        result.errors,
        contains(OperationalLotValidator.numberRequiredError),
      );
      expect(
        result.errors,
        contains(OperationalLotValidator.statusRequiredError),
      );
    });

    test('rejects empty optional strings when provided', () {
      final result = OperationalLotValidator.validateFields(
        quoteId: 'quote-1',
        number: 'LOT-2026-0001',
        status: OperationalLotStatus.planned,
        eventName: '   ',
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(OperationalLotValidator.eventNameEmptyError),
      );
    });

    test('rejects a past event date', () {
      final result = OperationalLotValidator.validateFields(
        quoteId: 'quote-1',
        number: 'LOT-2026-0001',
        status: OperationalLotStatus.planned,
        eventDate: DateTime.now().subtract(const Duration(days: 1)),
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(OperationalLotValidator.dateNotInFutureError),
      );
    });

    test('rejects an inactive responsible member', () {
      final result = OperationalLotValidator.validateFields(
        quoteId: 'quote-1',
        number: 'LOT-2026-0001',
        status: OperationalLotStatus.planned,
        responsibleTeamMemberId: 'tm-1',
        hasActiveResponsible: false,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(OperationalLotValidator.responsibleNotActiveError),
      );
    });

    test('accepts a lot without optional data', () {
      final result = OperationalLotValidator.validateFields(
        quoteId: 'quote-1',
        number: 'LOT-2026-0001',
        status: OperationalLotStatus.planned,
      );

      expect(result.isValid, isTrue);
    });
  });
}
