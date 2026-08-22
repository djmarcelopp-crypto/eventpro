import '../models/lot_checklist_category.dart';
import '../models/lot_checklist_item.dart';
import 'lot_validation_result.dart';

abstract class LotChecklistItemValidator {
  static const titleRequiredError = 'Informe o título do item';
  static const categoryRequiredError = 'Selecione uma categoria';
  static const invalidSortOrderError = 'Ordem inválida';
  static const completedAtRequiredError =
      'Informe a data de conclusão do item';
  static const completedAtWithoutDoneError =
      'O item concluído deve estar marcado como feito';

  static LotValidationResult validateFields({
    String? title,
    LotChecklistCategory? category,
    int? sortOrder,
    bool isDone = false,
    DateTime? completedAt,
  }) {
    final errors = <String>[];

    if (title == null || title.trim().isEmpty) {
      errors.add(titleRequiredError);
    }
    if (category == null) {
      errors.add(categoryRequiredError);
    }
    if (sortOrder == null || sortOrder < 0) {
      errors.add(invalidSortOrderError);
    }
    if (isDone && completedAt == null) {
      errors.add(completedAtRequiredError);
    }
    if (completedAt != null && !isDone) {
      errors.add(completedAtWithoutDoneError);
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(LotChecklistItem item) {
    return validateFields(
      title: item.title,
      category: item.category,
      sortOrder: item.sortOrder,
      isDone: item.isDone,
      completedAt: item.completedAt,
    );
  }
}
