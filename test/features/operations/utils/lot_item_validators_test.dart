import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_item_validator.dart';
import 'package:eventpro/features/operations/utils/lot_equipment_item_validator.dart';
import 'package:eventpro/features/operations/utils/lot_movement_validator.dart';
import 'package:eventpro/features/operations/utils/lot_team_member_validator.dart';
import 'package:eventpro/features/operations/utils/lot_vehicle_validator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('LotEquipmentItemValidator', () {
    test('accepts a valid line', () {
      final result = LotEquipmentItemValidator.validateFields(
        equipmentId: 'eq-1',
        equipmentName: 'Caixa de Som',
        plannedQuantity: 10,
      );

      expect(result.isValid, isTrue);
    });

    test('rejects missing references and invalid quantities', () {
      final result = LotEquipmentItemValidator.validateFields(
        plannedQuantity: 0,
        separatedQuantity: -1,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.equipmentRequiredError),
      );
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.plannedQuantityError),
      );
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.negativeQuantityError),
      );
    });

    test('rejects return above departure and separation above planned', () {
      final overReturn = LotEquipmentItemValidator.validateFields(
        equipmentId: 'eq-1',
        equipmentName: 'X',
        plannedQuantity: 10,
        departureQuantity: 8,
        returnQuantity: 9,
      );
      expect(
        overReturn.errors,
        contains(LotEquipmentItemValidator.returnExceedsDepartureError),
      );

      final overSeparation = LotEquipmentItemValidator.validateFields(
        equipmentId: 'eq-1',
        equipmentName: 'X',
        plannedQuantity: 10,
        separatedQuantity: 11,
      );
      expect(
        overSeparation.errors,
        contains(LotEquipmentItemValidator.separatedExceedsPlannedError),
      );
    });

    test('rejects check above separated', () {
      final result = LotEquipmentItemValidator.validateFields(
        equipmentId: 'eq-1',
        equipmentName: 'X',
        plannedQuantity: 10,
        separatedQuantity: 5,
        checkedQuantity: 6,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.checkedExceedsSeparatedError),
      );
    });

    test('rejects departure above checked', () {
      final result = LotEquipmentItemValidator.validateFields(
        equipmentId: 'eq-1',
        equipmentName: 'X',
        plannedQuantity: 10,
        separatedQuantity: 10,
        checkedQuantity: 5,
        departureQuantity: 6,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(LotEquipmentItemValidator.departureExceedsCheckedError),
      );
    });

    test('accepts the full quantity chain', () {
      final result = LotEquipmentItemValidator.validateFields(
        equipmentId: 'eq-1',
        equipmentName: 'X',
        plannedQuantity: 10,
        separatedQuantity: 10,
        checkedQuantity: 10,
        departureQuantity: 8,
        returnQuantity: 8,
      );

      expect(result.isValid, isTrue);
    });

    test('validate() runs against a real line', () {
      final result = LotEquipmentItemValidator.validate(
        buildLotEquipmentItem(),
      );
      expect(result.isValid, isTrue);
    });
  });

  group('LotTeamMemberValidator', () {
    test('accepts a member with snapshot fields', () {
      final result = LotTeamMemberValidator.validateFields(
        teamMemberId: 'tm-1',
        roleId: 'role-1',
        name: 'João',
        roleName: 'Técnico',
        dailyRate: 45000,
        professionalRating: 5,
      );

      expect(result.isValid, isTrue);
    });

    test('rejects missing fields and out-of-range rating', () {
      final missing = LotTeamMemberValidator.validateFields(
        dailyRate: -1,
        professionalRating: 9,
      );

      expect(missing.isValid, isFalse);
      expect(
        missing.errors,
        contains(LotTeamMemberValidator.memberRequiredError),
      );
      expect(
        missing.errors,
        contains(LotTeamMemberValidator.negativeDailyRateError),
      );
      expect(
        missing.errors,
        contains(LotTeamMemberValidator.invalidRatingError),
      );
    });
  });

  group('LotVehicleValidator', () {
    test('accepts a valid vehicle', () {
      final result = LotVehicleValidator.validateFields(
        vehicleId: 'veh-1',
        plate: 'ABC1D23',
      );

      expect(result.isValid, isTrue);
    });

    test('rejects a reversed planned window', () {
      final result = LotVehicleValidator.validateFields(
        vehicleId: 'veh-1',
        plate: 'ABC1D23',
        plannedDepartureAt: DateTime.utc(2026, 3, 14, 20, 0),
        plannedReturnAt: DateTime.utc(2026, 3, 14, 8, 0),
      );

      expect(result.isValid, isFalse);
      expect(result.errors, contains(LotVehicleValidator.windowError));
    });
  });

  group('LotChecklistItemValidator', () {
    test('accepts a valid item', () {
      final result = LotChecklistItemValidator.validateFields(
        title: 'Conferir cabos',
        category: LotChecklistCategory.cables,
        sortOrder: 1,
      );

      expect(result.isValid, isTrue);
    });

    test('requires completedAt when done', () {
      final result = LotChecklistItemValidator.validateFields(
        title: 'Conferir',
        category: LotChecklistCategory.cables,
        sortOrder: 1,
        isDone: true,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(LotChecklistItemValidator.completedAtRequiredError),
      );
    });
  });

  group('LotMovementValidator', () {
    test('accepts a valid movement', () {
      final result = LotMovementValidator.validateFields(
        kind: LotMovementKind.departure,
        occurredAt: DateTime.utc(2026, 3, 14, 8, 0),
        lotVehicleId: 'lv-1',
        lotHasVehicles: true,
      );

      expect(result.isValid, isTrue);
    });

    test('requires the vehicle when the lot has vehicles', () {
      final result = LotMovementValidator.validateFields(
        kind: LotMovementKind.departure,
        occurredAt: DateTime.utc(2026, 3, 14, 8, 0),
        lotHasVehicles: true,
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(
          LotMovementValidator.vehicleRequiredWhenLotHasVehiclesError,
        ),
      );
    });

    test('rejects a movement in the future', () {
      final result = LotMovementValidator.validateFields(
        kind: LotMovementKind.departure,
        occurredAt: DateTime.now().add(const Duration(days: 1)),
      );

      expect(result.isValid, isFalse);
      expect(
        result.errors,
        contains(LotMovementValidator.occurredAtInFutureError),
      );
    });
  });
}
