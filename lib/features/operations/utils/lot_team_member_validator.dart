import '../models/lot_team_member.dart';
import 'lot_validation_result.dart';

abstract class LotTeamMemberValidator {
  static const memberRequiredError = 'Selecione um colaborador';
  static const roleRequiredError = 'Selecione uma função';
  static const nameRequiredError = 'Informe o nome do colaborador';
  static const roleNameRequiredError = 'Informe a função no lote';
  static const negativeDailyRateError = 'A diária não pode ser negativa';
  static const invalidRatingError =
      'A avaliação profissional deve estar entre 1 e 5';

  static LotValidationResult validateFields({
    String? teamMemberId,
    String? roleId,
    String? name,
    String? roleName,
    int? dailyRate,
    int? professionalRating,
  }) {
    final errors = <String>[];

    if (teamMemberId == null || teamMemberId.trim().isEmpty) {
      errors.add(memberRequiredError);
    }
    if (roleId == null || roleId.trim().isEmpty) {
      errors.add(roleRequiredError);
    }
    if (name == null || name.trim().isEmpty) {
      errors.add(nameRequiredError);
    }
    if (roleName == null || roleName.trim().isEmpty) {
      errors.add(roleNameRequiredError);
    }
    if (dailyRate == null || dailyRate < 0) {
      errors.add(negativeDailyRateError);
    }
    if (professionalRating != null &&
        (professionalRating < 1 || professionalRating > 5)) {
      errors.add(invalidRatingError);
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(LotTeamMember member) {
    return validateFields(
      teamMemberId: member.teamMemberId,
      roleId: member.roleId,
      name: member.name,
      roleName: member.roleName,
      dailyRate: member.dailyRate,
      professionalRating: member.professionalRating,
    );
  }
}
