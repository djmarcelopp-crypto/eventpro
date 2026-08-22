/// Aplicabilidade/categoria de uma cláusula padrão da biblioteca.
///
/// Permite indicar se a cláusula se aplica a todos os tipos de evento ou a um
/// segmento específico (casamento, 15 anos, corporativo, show, formatura,
/// outro). A biblioteca permite filtrar por aplicabilidade.
enum ContractClauseApplicability {
  todos('todos', 'Todos'),
  casamento('casamento', 'Casamento'),
  quinzeAnos('quinze_anos', '15 anos'),
  corporativo('corporativo', 'Corporativo'),
  show('show', 'Show'),
  formatura('formatura', 'Formatura'),
  outro('outro', 'Outro');

  const ContractClauseApplicability(this.storageKey, this.label);

  /// Valor persistido no banco (estável, independente da exibição).
  final String storageKey;

  /// Rótulo exibido na interface.
  final String label;

  static ContractClauseApplicability fromStorage(String? value) {
    for (final applicability in values) {
      if (applicability.storageKey == value) return applicability;
    }
    return ContractClauseApplicability.todos;
  }
}
