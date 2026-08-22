import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OperationalLotStatus labels', () {
    test('maps every status to a pt-BR label', () {
      expect(OperationalLotStatus.planned.label, 'Planejado');
      expect(OperationalLotStatus.preparing.label, 'Em preparação');
      expect(OperationalLotStatus.ready.label, 'Pronto');
      expect(OperationalLotStatus.inOperation.label, 'Em operação');
      expect(OperationalLotStatus.returning.label, 'Em retorno');
      expect(OperationalLotStatus.review.label, 'Conferência de retorno');
      expect(OperationalLotStatus.finalized.label, 'Finalizado');
      expect(OperationalLotStatus.cancelled.label, 'Cancelado');
    });
  });

  group('OperationalLotStatus.fromNameOrNull', () {
    test('resolves a valid storage name', () {
      expect(
        OperationalLotStatusLabels.fromNameOrNull('preparing'),
        OperationalLotStatus.preparing,
      );
    });

    test('returns null for unknown or blank input', () {
      expect(OperationalLotStatusLabels.fromNameOrNull('foo'), isNull);
      expect(OperationalLotStatusLabels.fromNameOrNull(''), isNull);
      expect(OperationalLotStatusLabels.fromNameOrNull(null), isNull);
    });
  });
}
