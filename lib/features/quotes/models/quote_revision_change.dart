/// Tipo canônico de uma alteração feita em um orçamento após a aprovação.
///
/// O `storageName` é a forma persistida no banco (`quote_revision_changes.kind`).
/// Valores desconhecidos (ex.: versões futuras do app) caem em [other] — a
/// leitura nunca quebra por causa de um kind novo.
enum QuoteRevisionChangeKind {
  itemAdded('item_added'),
  itemRemoved('item_removed'),
  itemQuantityChanged('item_quantity_changed'),
  unitPriceChanged('unit_price_changed'),
  packageReplaced('package_replaced'),
  discountChanged('discount_changed'),
  freightChanged('freight_changed'),
  paymentTermsChanged('payment_terms_changed'),
  notesChanged('notes_changed'),
  other('other');

  const QuoteRevisionChangeKind(this.storageName);

  final String storageName;

  static QuoteRevisionChangeKind fromStorageName(String value) {
    return QuoteRevisionChangeKind.values.firstWhere(
      (kind) => kind.storageName == value,
      orElse: () => QuoteRevisionChangeKind.other,
    );
  }
}

/// Registro de domínio de uma alteração feita em um orçamento após a
/// aprovação (FASE 3 — Orçamentos, Etapa 1).
///
/// Fundação de dados: ainda não há fluxo de UI que crie essas alterações,
/// mas o modelo já espelha a tabela persistida para que o mapper e o
/// repository consigam carregá-las a partir do banco.
class QuoteRevisionChange {
  const QuoteRevisionChange({
    required this.id,
    required this.kind,
    required this.description,
    required this.changedAt,
    this.fieldName,
    this.beforeValue,
    this.afterValue,
    this.reviewed = false,
    this.reviewedAt,
  });

  final String id;
  final QuoteRevisionChangeKind kind;
  final String description;
  final String? fieldName;
  final String? beforeValue;
  final String? afterValue;
  final DateTime changedAt;
  final bool reviewed;
  final DateTime? reviewedAt;
}
