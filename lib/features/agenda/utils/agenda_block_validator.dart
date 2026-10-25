import '../models/agenda_block.dart';

class AgendaBlockValidationResult {
  const AgendaBlockValidationResult({required this.errors});

  final List<String> errors;

  bool get isValid => errors.isEmpty;
}

abstract class AgendaBlockValidator {
  // Mensagens neutras: o mesmo formulário cria evento real e bloqueio de
  // disponibilidade. Dizer "do bloqueio" faria um evento ser tratado como
  // bloqueio logo na primeira mensagem de erro.
  static const titleRequiredError = 'Informe um título para o compromisso';
  static const startRequiredError = 'Informe o início do compromisso';
  static const endRequiredError = 'Informe o fim do compromisso';
  static const endAfterStartError = 'O fim deve ser posterior ao início';

  static AgendaBlockValidationResult validateFields({
    String? title,
    DateTime? start,
    DateTime? end,
  }) {
    final errors = <String>[];

    if (title == null || title.trim().isEmpty) {
      errors.add(titleRequiredError);
    }
    if (start == null) {
      errors.add(startRequiredError);
    }
    if (end == null) {
      errors.add(endRequiredError);
    }
    if (start != null && end != null && !end.isAfter(start)) {
      errors.add(endAfterStartError);
    }

    return AgendaBlockValidationResult(errors: List.unmodifiable(errors));
  }

  static AgendaBlockValidationResult validate(AgendaBlock block) {
    return validateFields(
      title: block.title,
      start: block.start,
      end: block.end,
    );
  }
}
