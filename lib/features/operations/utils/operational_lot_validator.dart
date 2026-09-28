import '../models/operational_lot.dart';
import '../models/operational_lot_status.dart';
import 'lot_validation_result.dart';

abstract class OperationalLotValidator {
  static const quoteRequiredError = 'Selecione um orçamento de origem';
  static const numberRequiredError = 'Informe o número do lote';
  static const statusRequiredError = 'Selecione um status';
  static const eventNameEmptyError = 'Informe o nome do evento';
  static const clientNameEmptyError = 'Informe o nome do cliente';
  static const venueNameEmptyError = 'Informe o local do evento';
  static const dateNotInFutureError =
      'A data do evento não pode estar no passado';
  static const responsibleRequiredEmptyError =
      'Informe o responsável pela operação';
  static const responsibleNotActiveError =
      'O responsável deve ser um colaborador ativo';

  static LotValidationResult validateFields({
    String? quoteId,
    String? number,
    OperationalLotStatus? status,
    String? eventName,
    String? clientName,
    DateTime? eventDate,
    String? venueName,
    String? responsibleTeamMemberId,
    bool hasActiveResponsible = true,
  }) {
    final errors = <String>[];

    if (quoteId == null || quoteId.trim().isEmpty) {
      errors.add(quoteRequiredError);
    }
    if (number == null || number.trim().isEmpty) {
      errors.add(numberRequiredError);
    }
    if (status == null) {
      errors.add(statusRequiredError);
    }
    if (responsibleTeamMemberId != null &&
        responsibleTeamMemberId.trim().isEmpty) {
      errors.add(responsibleRequiredEmptyError);
    }
    if (responsibleTeamMemberId != null && !hasActiveResponsible) {
      errors.add(responsibleNotActiveError);
    }
    if (eventDate != null && eventDate.isBefore(DateTime.now())) {
      errors.add(dateNotInFutureError);
    }
    if (eventName != null && eventName.trim().isEmpty) {
      errors.add(eventNameEmptyError);
    }
    if (clientName != null && clientName.trim().isEmpty) {
      errors.add(clientNameEmptyError);
    }
    if (venueName != null && venueName.trim().isEmpty) {
      errors.add(venueNameEmptyError);
    }

    return LotValidationResult(errors: List.unmodifiable(errors));
  }

  static LotValidationResult validate(
    OperationalLot lot, {
    bool hasActiveResponsible = true,
  }) {
    return validateFields(
      quoteId: lot.quoteId,
      number: lot.number,
      status: lot.status,
      eventName: lot.eventName,
      clientName: lot.clientName,
      eventDate: lot.eventDate,
      venueName: lot.venueName,
      responsibleTeamMemberId: lot.responsibleTeamMemberId,
      hasActiveResponsible: hasActiveResponsible,
    );
  }
}
