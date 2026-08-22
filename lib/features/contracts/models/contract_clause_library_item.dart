import 'contract_clause_applicability.dart';

/// Cláusula padrão da BIBLIOTECA DE CLÁUSULAS.
///
/// Reutilizável entre contratos. Ao ser aplicada a um contrato, é feita uma
/// cópia em [ContractClause] — a biblioteca permanece como fonte imutável
/// para contratos já emitidos.
class ContractClauseLibraryItem {
  const ContractClauseLibraryItem({
    required this.id,
    required this.title,
    required this.content,
    this.summary,
    this.applicability = ContractClauseApplicability.todos,
    this.active = true,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;

  /// Descrição/resumo curto exibido na lista da biblioteca (opcional).
  final String? summary;

  /// Conteúdo integral do texto jurídico da cláusula.
  final String content;

  /// Aplicabilidade/categoria do evento.
  final ContractClauseApplicability applicability;

  final bool active;
  final int position;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Texto exibido como resumo quando [summary] não é informado.
  String get displaySummary {
    final value = summary?.trim();
    if (value != null && value.isNotEmpty) return value;
    return content.trim();
  }

  ContractClauseLibraryItem copyWith({
    String? id,
    String? title,
    String? content,
    String? summary,
    ContractClauseApplicability? applicability,
    bool? active,
    int? position,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearSummary = false,
  }) {
    return ContractClauseLibraryItem(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      summary: clearSummary ? null : (summary ?? this.summary),
      applicability: applicability ?? this.applicability,
      active: active ?? this.active,
      position: position ?? this.position,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ContractClauseLibraryItem &&
            other.id == id &&
            other.title == title &&
            other.summary == summary &&
            other.content == content &&
            other.applicability == applicability &&
            other.active == active &&
            other.position == position &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        title,
        summary,
        content,
        applicability,
        active,
        position,
        createdAt,
        updatedAt,
      );
}
