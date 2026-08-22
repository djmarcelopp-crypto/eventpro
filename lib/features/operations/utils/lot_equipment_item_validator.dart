import '../models/lot_equipment_item.dart';
import 'lot_validation_result.dart';

abstract class LotEquipmentItemValidator {
  static const equipmentRequiredError = 'Selecione um equipamento';
  static const equipmentNameEmptyError = 'Informe o nome do equipamento';
  static const plannedQuantityError = 'Informe a quantidade planejada';
  static const negativeQuantityError =
      'Quantidades não podem ser negativas';
  static const returnExceedsDepartureError =
      'O retorno não pode exceder a quantidade que saiu';
  static const separatedExceedsPlannedError =
      'A quantidade separada não pode exceder a planejada';
  static const checkedExceedsSeparatedError =
      'A quantidade conferida não pode exceder a separada';
  static const departureExceedsCheckedError =
      'A quantidade de saída não pode exceder a conferida';

  static LotValidationResult validateFields({
    String? equipmentId,
    String? equipmentName,
    int? plannedQuantity,
    int separatedQuantity = 0,
    int checkedQuantity = 0,
    int departureQuantity = 0,
    int returnQuantity = 0,
  }) {
    final errors = <String>[];

    if (equipmentId == null || equipmentId.trim().isEmpty) {
      errors.add(equipmentRequiredError);
    }
    if (equipmentName == null || equipmentName.trim().isEmpty) {
      errors.add(equipmentNameEmptyError);
    }
    if (plannedQuantity == null || plannedQuantity <= 0) {
      errors.add(plannedQuantityError);
    }
    if (separatedQuantity < 0 ||
        checkedQuantity < 0 ||
        departureQuantity < 0 ||
        returnQuantity < 0) {
      errors.add(negativeQuantityError);
    }
    if (plannedQuantity != null && separatedQuantity > plannedQuantity) {
      errors.add(separatedExceedsPlannedError);
    }
    if (checkedQuantity > separatedQuantity) {
      errors.add(checkedExceedsSeparatedError);
    }
    if (departureQuantity > checkedQuantity) {
      errors.add(departureExceedsCheckedError);
    }
    if (returnQuantity > departureQuantity) {
      errors.add(returnExceedsDepartureError);
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(LotEquipmentItem item) {
    return validateFields(
      equipmentId: item.equipmentId,
      equipmentName: item.equipmentName,
      plannedQuantity: item.plannedQuantity,
      separatedQuantity: item.separatedQuantity,
      checkedQuantity: item.checkedQuantity,
      departureQuantity: item.departureQuantity,
      returnQuantity: item.returnQuantity,
    );
  }
}
