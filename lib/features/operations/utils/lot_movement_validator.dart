import '../models/lot_movement.dart';
import '../models/lot_movement_kind.dart';
import 'lot_validation_result.dart';

abstract class LotMovementValidator {
  static const kindRequiredError = 'Selecione o tipo do movimento';
  static const occurredAtRequiredError =
      'Informe a data e hora do movimento';
  static const occurredAtInFutureError =
      'O movimento não pode estar no futuro';
  static const vehicleRequiredWhenLotHasVehiclesError =
      'Informe o veículo que realizou o movimento';
  static const responsibleEmptyError = 'Informe o responsável pelo movimento';

  static LotValidationResult validateFields({
    LotMovementKind? kind,
    DateTime? occurredAt,
    String? lotVehicleId,
    String? responsibleTeamMemberId,
    bool lotHasVehicles = false,
  }) {
    final errors = <String>[];

    if (kind == null) {
      errors.add(kindRequiredError);
    }
    if (occurredAt == null) {
      errors.add(occurredAtRequiredError);
    } else if (occurredAt.isAfter(DateTime.now())) {
      errors.add(occurredAtInFutureError);
    }
    if (lotHasVehicles && (lotVehicleId == null || lotVehicleId.isEmpty)) {
      errors.add(vehicleRequiredWhenLotHasVehiclesError);
    }
    if (responsibleTeamMemberId != null &&
        responsibleTeamMemberId.trim().isEmpty) {
      errors.add(responsibleEmptyError);
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(
    LotMovement movement, {
    bool lotHasVehicles = false,
  }) {
    return validateFields(
      kind: movement.kind,
      occurredAt: movement.occurredAt,
      lotVehicleId: movement.lotVehicleId,
      responsibleTeamMemberId: movement.responsibleTeamMemberId,
      lotHasVehicles: lotHasVehicles,
    );
  }
}
