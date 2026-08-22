import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('LotMovement', () {
    test('ties the movement to the performing vehicle', () {
      final movement = buildLotMovement();

      expect(movement.lotVehicleId, 'lv-1');
      expect(movement.lotId, 'lot-1');
      expect(movement.kind, LotMovementKind.departure);
      expect(movement.occurredAt, DateTime.utc(2026, 3, 14, 8, 0));
      expect(movement.responsibleTeamMemberId, 'tm-1');
    });

    test('vehicle is optional (lots without vehicles)', () {
      final movement = buildLotMovement(lotVehicleId: null);
      expect(movement.lotVehicleId, isNull);
    });

    test('copyWith updates and clears optional fields', () {
      final movement = buildLotMovement();

      final updated = movement.copyWith(
        kind: LotMovementKind.returning,
        notes: 'chegou com atraso',
      );

      expect(updated.kind, LotMovementKind.returning);
      expect(updated.notes, 'chegou com atraso');
      expect(updated.lotVehicleId, movement.lotVehicleId);

      final cleared = updated.copyWith(clearVehicle: true, clearNotes: true);
      expect(cleared.lotVehicleId, isNull);
      expect(cleared.notes, isNull);
      expect(cleared.kind, LotMovementKind.returning);
    });
  });

  group('LotMovementKind', () {
    test('maps to pt-BR labels', () {
      expect(LotMovementKind.departure.label, 'Saída');
      expect(LotMovementKind.arrival.label, 'Chegada');
      expect(LotMovementKind.returning.label, 'Retorno');
    });

    test('fromNameOrNull round-trips storage names', () {
      expect(
        LotMovementKindLabels.fromNameOrNull('returning'),
        LotMovementKind.returning,
      );
      expect(LotMovementKindLabels.fromNameOrNull('departure'), isNotNull);
      expect(
        LotMovementKindLabels.fromNameOrNull('arrival'),
        LotMovementKind.arrival,
      );
      expect(LotMovementKindLabels.fromNameOrNull('unknown'), isNull);
      expect(LotMovementKindLabels.fromNameOrNull(''), isNull);
    });
  });
}
