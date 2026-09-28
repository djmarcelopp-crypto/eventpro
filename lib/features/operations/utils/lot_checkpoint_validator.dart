import '../models/lot_checkpoint.dart';
import '../models/lot_checkpoint_type.dart';
import 'lot_validation_result.dart';

abstract class LotCheckpointValidator {
  static const typeRequiredError = 'Selecione o tipo do checkpoint';
  static const occurredAtRequiredError = 'Informe a data e hora do checkpoint';
  static const occurredAtInFutureError =
      'O checkpoint não pode estar no futuro';
  static const responsibleEmptyError = 'Informe o responsável pelo checkpoint';
  static const quantityNegativeError =
      'A quantidade conferida não pode ser negativa';
  static const quantityPositiveRequiredError =
      'A quantidade conferida deve ser maior que zero';

  static LotValidationResult validateFields({
    LotCheckpointType? type,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? observation,
    int? quantityChecked,
  }) {
    final errors = <String>[];

    if (type == null) {
      errors.add(typeRequiredError);
    }
    if (occurredAt == null) {
      errors.add(occurredAtRequiredError);
    } else if (occurredAt.isAfter(DateTime.now())) {
      errors.add(occurredAtInFutureError);
    }
    if (responsibleTeamMemberId != null &&
        responsibleTeamMemberId.trim().isEmpty) {
      errors.add(responsibleEmptyError);
    }
    if (quantityChecked != null) {
      if (quantityChecked < 0) {
        errors.add(quantityNegativeError);
      } else if (quantityChecked == 0) {
        errors.add(quantityPositiveRequiredError);
      }
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(LotCheckpoint checkpoint) {
    return validateFields(
      type: checkpoint.type,
      occurredAt: checkpoint.occurredAt,
      responsibleTeamMemberId: checkpoint.responsibleTeamMemberId,
      observation: checkpoint.observation,
      quantityChecked: checkpoint.quantityChecked,
    );
  }
}
