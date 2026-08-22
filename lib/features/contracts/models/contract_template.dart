import 'contract_template_category.dart';
import 'contract_template_clause.dart';

/// Modelo reutilizável de contrato (MODELO ≠ BIBLIOTECA).
///
/// O MODELO é um conjunto ORDENADO de cláusulas + configuração do tipo de
/// evento ([ContractTemplateCategory]). As cláusulas são referências à
/// biblioteca ([ContractTemplateClause]) — o texto nunca é duplicado aqui.
///
/// Ao criar um contrato a partir de um modelo, as cláusulas são COPIADAS para
/// o contrato (nunca há vínculo mutável): alterar o modelo depois não altera
/// contratos já criados, e alterar uma cláusula do contrato não altera o
/// modelo nem a biblioteca.
class ContractTemplate {
  const ContractTemplate({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.active = true,
    this.category = ContractTemplateCategory.geral,
    this.sortOrder = 0,
    this.clauses = const [],
  });

  final String id;
  final String name;
  final String? description;
  final bool active;
  final ContractTemplateCategory category;

  /// Ordenação manual dos modelos na listagem (0, 1, 2…).
  final int sortOrder;

  /// Referências ordenadas às cláusulas da biblioteca.
  final List<ContractTemplateClause> clauses;

  final DateTime createdAt;
  final DateTime updatedAt;

  int get clauseCount => clauses.length;

  ContractTemplate copyWith({
    String? id,
    String? name,
    String? description,
    bool? active,
    ContractTemplateCategory? category,
    int? sortOrder,
    List<ContractTemplateClause>? clauses,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearDescription = false,
  }) {
    return ContractTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      description:
          clearDescription ? null : (description ?? this.description),
      active: active ?? this.active,
      category: category ?? this.category,
      sortOrder: sortOrder ?? this.sortOrder,
      clauses: clauses ?? this.clauses,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ContractTemplate &&
            other.id == id &&
            other.name == name &&
            other.description == description &&
            other.active == active &&
            other.category == category &&
            other.sortOrder == sortOrder &&
            _sameClauses(other.clauses) &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        description,
        active,
        category,
        sortOrder,
        Object.hashAll(clauses),
        createdAt,
        updatedAt,
      );

  bool _sameClauses(List<ContractTemplateClause> other) {
    if (other.length != clauses.length) return false;
    for (var i = 0; i < clauses.length; i++) {
      if (clauses[i] != other[i]) return false;
    }
    return true;
  }
}
