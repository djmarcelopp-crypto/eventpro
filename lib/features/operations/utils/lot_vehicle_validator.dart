import '../models/lot_vehicle.dart';
import 'lot_validation_result.dart';

abstract class LotVehicleValidator {
  static const vehicleRequiredError = 'Selecione um veículo';
  static const plateRequiredError = 'Informe a placa do veículo';
  static const windowError =
      'O retorno planejado deve ser após a saída planejada';
  static const driverEmptyError = 'Informe o motorista do veículo';

  static LotValidationResult validateFields({
    String? vehicleId,
    String? plate,
    DateTime? plannedDepartureAt,
    DateTime? plannedReturnAt,
    String? driverTeamMemberId,
  }) {
    final errors = <String>[];

    if (vehicleId == null || vehicleId.trim().isEmpty) {
      errors.add(vehicleRequiredError);
    }
    if (plate == null || plate.trim().isEmpty) {
      errors.add(plateRequiredError);
    }
    if (plannedDepartureAt != null &&
        plannedReturnAt != null &&
        !plannedReturnAt.isAfter(plannedDepartureAt)) {
      errors.add(windowError);
    }
    if (driverTeamMemberId != null && driverTeamMemberId.trim().isEmpty) {
      errors.add(driverEmptyError);
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(LotVehicle vehicle) {
    return validateFields(
      vehicleId: vehicle.vehicleId,
      plate: vehicle.plate,
      plannedDepartureAt: vehicle.plannedDepartureAt,
      plannedReturnAt: vehicle.plannedReturnAt,
      driverTeamMemberId: vehicle.driverTeamMemberId,
    );
  }
}
