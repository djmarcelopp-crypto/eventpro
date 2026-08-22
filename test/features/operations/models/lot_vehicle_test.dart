import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('LotVehicle', () {
    test('references vehicle and snapshots the plate', () {
      final vehicle = buildLotVehicle();

      expect(vehicle.vehicleId, 'veh-1');
      expect(vehicle.plate, 'ABC1D23');
      expect(vehicle.driverTeamMemberId, 'tm-2');
      expect(
        vehicle.plannedDepartureAt,
        DateTime.utc(2026, 3, 14, 8, 0),
      );
      expect(vehicle.plannedReturnAt, DateTime.utc(2026, 3, 14, 23, 0));
    });

    test('planned window is optional', () {
      final vehicle = LotVehicle(
        id: 'lv-1',
        lotId: 'lot-1',
        vehicleId: 'veh-1',
        plate: 'ABC1D23',
        driverTeamMemberId: null,
        createdAt: DateTime.utc(2026, 1, 1, 12, 0, 0),
        updatedAt: DateTime.utc(2026, 1, 1, 12, 0, 0),
      );

      expect(vehicle.plannedDepartureAt, isNull);
      expect(vehicle.plannedReturnAt, isNull);
    });

    test('copyWith updates and clears optional fields', () {
      final vehicle = buildLotVehicle();
      final updated = vehicle.copyWith(plate: 'XYZ9Z99');

      expect(updated.plate, 'XYZ9Z99');
      expect(updated.vehicleId, vehicle.vehicleId);

      final cleared = updated.copyWith(
        clearDriver: true,
        clearPlannedDeparture: true,
      );
      expect(cleared.driverTeamMemberId, isNull);
      expect(cleared.plannedDepartureAt, isNull);
      expect(cleared.plannedReturnAt, vehicle.plannedReturnAt);
    });
  });
}
