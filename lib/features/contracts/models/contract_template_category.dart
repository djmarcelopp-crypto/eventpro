/// Categoria/tipo de evento de um modelo de contrato.
///
/// O MODELO define a composição e ordem das cláusulas + a configuração do
/// tipo de evento. A categoria é exibida nos cards e orienta a seleção do
/// modelo ao gerar um contrato a partir de um orçamento.
enum ContractTemplateCategory {
  geral('geral', 'Geral'),
  casamento('casamento', 'Casamento'),
  quinzeAnos('quinze_anos', 'Aniversário / 15 Anos'),
  corporativo('corporativo', 'Corporativo'),
  show('show', 'Show / Produção'),
  formatura('formatura', 'Formatura'),
  outro('outro', 'Outro');

  const ContractTemplateCategory(this.storageKey, this.label);

  /// Valor persistido no banco (estável, independente da exibição).
  final String storageKey;

  /// Rótulo exibido na interface.
  final String label;

  static ContractTemplateCategory fromStorage(String? value) {
    for (final category in values) {
      if (category.storageKey == value) return category;
    }
    return ContractTemplateCategory.geral;
  }
}
