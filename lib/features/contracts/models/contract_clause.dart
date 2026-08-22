/// Cláusula de um contrato específico (cópia própria).
///
/// O conteúdo é sempre uma cópia: quando originada da biblioteca,
/// [sourceLibraryId] rastreia a origem, mas o texto aqui é independente —
/// alterações na biblioteca não afetam contratos já gerados.
class ContractClause {
  const ContractClause({
    required this.id,
    required this.contractId,
    this.sourceLibraryId,
    required this.position,
    required this.title,
    required this.content,
    this.editedFromLibrary = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String contractId;
  final String? sourceLibraryId;
  final int position;
  final String title;
  final String content;
  final bool editedFromLibrary;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isFromLibrary => sourceLibraryId != null;

  ContractClause copyWith({
    String? id,
    String? contractId,
    String? sourceLibraryId,
    int? position,
    String? title,
    String? content,
    bool? editedFromLibrary,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearSourceLibraryId = false,
  }) {
    return ContractClause(
      id: id ?? this.id,
      contractId: contractId ?? this.contractId,
      sourceLibraryId: clearSourceLibraryId
          ? null
          : (sourceLibraryId ?? this.sourceLibraryId),
      position: position ?? this.position,
      title: title ?? this.title,
      content: content ?? this.content,
      editedFromLibrary: editedFromLibrary ?? this.editedFromLibrary,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ContractClause &&
            other.id == id &&
            other.contractId == contractId &&
            other.sourceLibraryId == sourceLibraryId &&
            other.position == position &&
            other.title == title &&
            other.content == content &&
            other.editedFromLibrary == editedFromLibrary &&
            other.createdAt == createdAt &&
            other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        contractId,
        sourceLibraryId,
        position,
        title,
        content,
        editedFromLibrary,
        createdAt,
        updatedAt,
      );
}
