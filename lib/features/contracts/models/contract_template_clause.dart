/// Cláusula referenciada por um [ContractTemplate] — composição/ordem.
///
/// O modelo NÃO duplica o texto jurídico: referencia a cláusula da biblioteca
/// por [libraryClauseId] e define apenas posição e obrigatoriedade. Ao criar
/// um contrato a partir do modelo, cada referência é resolvida e o texto é
/// COPIADO para o contrato ([ContractClause] independente).
class ContractTemplateClause {
  const ContractTemplateClause({
    required this.templateId,
    required this.libraryClauseId,
    required this.position,
    this.isMandatory = true,
    required this.createdAt,
    required this.updatedAt,
  });

  final String templateId;
  final String libraryClauseId;
  final int position;
  final bool isMandatory;
  final DateTime createdAt;
  final DateTime updatedAt;

  ContractTemplateClause copyWith({
    String? templateId,
    String? libraryClauseId,
    int? position,
    bool? isMandatory,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ContractTemplateClause(
      templateId: templateId ?? this.templateId,
      libraryClauseId: libraryClauseId ?? this.libraryClauseId,
      position: position ?? this.position,
      isMandatory: isMandatory ?? this.isMandatory,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ContractTemplateClause &&
            other.templateId == templateId &&
            other.libraryClauseId == libraryClauseId &&
            other.position == position &&
            other.isMandatory == isMandatory &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        templateId,
        libraryClauseId,
        position,
        isMandatory,
        createdAt,
        updatedAt,
      );
}
