import 'package:uuid/uuid.dart';

import '../data/repositories/contract_clause_repository.dart';
import '../data/repositories/contract_repository.dart';
import '../models/contract_clause.dart';
import '../models/contract_clause_operation_result.dart';
import '../models/contract_status.dart';
import 'contract_recommended_clauses_resolver.dart';

/// Regra de edição de cláusulas conforme a máquina de estados do contrato.
abstract class ContractClauseEditPolicy {
  static const Set<ContractStatus> editableStatuses = {
    ContractStatus.draft,
    ContractStatus.generated,
  };

  static bool isEditable(ContractStatus status) =>
      editableStatuses.contains(status);

  static bool isFrozen(ContractStatus status) =>
      status == ContractStatus.signed;
}

/// Orquestra a edição de cláusulas de um contrato (CRUD + cópia da biblioteca
/// + reordenação), respeitando a máquina de estados existente.
///
/// Regras:
/// - RASCUNHO / GERADO: editável.
/// - ENVIADO (aguardando assinatura): NÃO editável — o conteúdo já foi
///   enviado ao cliente; alterações posteriores seguem o workflow (aditivo
///   em fase futura).
/// - ASSINADO: totalmente congelado.
class ContractClauseService {
  ContractClauseService({
    required ContractRepository contractRepository,
    required ContractClauseRepository clauseRepository,
    DateTime Function()? clock,
  }) : _contractRepository = contractRepository,
       _clauseRepository = clauseRepository,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final ContractRepository _contractRepository;
  final ContractClauseRepository _clauseRepository;
  final DateTime Function() _clock;

  Future<List<ContractClause>> listByContractId(String contractId) {
    return _clauseRepository.listByContractId(contractId);
  }

  Future<ContractClauseOperationResult> addSpecificClause({
    required String contractId,
    required String title,
    required String content,
  }) async {
    final guard = await _guardEditable(contractId);
    if (guard != null) return guard;

    final validation = _validateContent(title, content);
    if (validation != null) return validation;

    final existing = await _clauseRepository.listByContractId(contractId);
    final now = _clock();
    final clause = ContractClause(
      id: _uuid.v7(),
      contractId: contractId,
      position: existing.length + 1,
      title: title.trim(),
      content: content.trim(),
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _clauseRepository.insert(clause);
      return ContractClauseOperationResult.success(clause);
    } catch (_) {
      return ContractClauseOperationResult.failure();
    }
  }

  /// Aplica uma cláusula da biblioteca ao contrato, criando uma CÓPIA.
  ///
  /// Regra fundamental: o contrato recebe uma cópia com `sourceLibraryId`
  /// apontando para a origem. Alterações futuras na biblioteca NÃO alteram
  /// contratos já gerados.
  Future<ContractClauseOperationResult> addFromLibrary({
    required String contractId,
    required ContractClauseLibraryItemSource libraryItem,
  }) async {
    final guard = await _guardEditable(contractId);
    if (guard != null) return guard;

    if (!libraryItem.active) {
      return ContractClauseOperationResult.libraryItemInactive();
    }

    final existing = await _clauseRepository.listByContractId(contractId);
    final now = _clock();
    final clause = ContractClause(
      id: _uuid.v7(),
      contractId: contractId,
      sourceLibraryId: libraryItem.id,
      position: existing.length + 1,
      title: libraryItem.title.trim(),
      content: libraryItem.content.trim(),
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _clauseRepository.insert(clause);
      return ContractClauseOperationResult.success(clause);
    } catch (_) {
      return ContractClauseOperationResult.failure();
    }
  }

  /// Aplica uma lista de cláusulas recomendadas ao contrato como CÓPIAS.
  ///
  /// Regra fundamental: NUNCA duplicar cláusulas já persistidas. Cláusulas
  /// recomendadas que já existem no contrato (mesmo `sourceLibraryId`) são
  /// ignoradas. Cada nova cláusula é uma cópia independente com
  /// `sourceLibraryId` rastreando a origem.
  Future<ContractClauseOperationResult> addRecommendedClauses({
    required String contractId,
    required List<RecommendedClauseSource> sources,
  }) async {
    final guard = await _guardEditable(contractId);
    if (guard != null) return guard;

    final existing = await _clauseRepository.listByContractId(contractId);
    final existingLibraryIds = existing
        .map((clause) => clause.sourceLibraryId)
        .whereType<String>()
        .toSet();
    final now = _clock();
    var nextPosition = existing.length + 1;

    try {
      for (final source in sources) {
        if (existingLibraryIds.contains(source.libraryId)) continue;
        await _clauseRepository.insert(
          ContractClause(
            id: _uuid.v7(),
            contractId: contractId,
            sourceLibraryId: source.libraryId,
            position: nextPosition++,
            title: source.title.trim(),
            content: source.content.trim(),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
      return ContractClauseOperationResult.successAll(
        await _clauseRepository.listByContractId(contractId),
      );
    } catch (_) {
      return ContractClauseOperationResult.failure();
    }
  }

  Future<ContractClauseOperationResult> updateClause({
    required String contractId,
    required String clauseId,
    required String title,
    required String content,
  }) async {
    final guard = await _guardEditable(contractId);
    if (guard != null) return guard;

    final validation = _validateContent(title, content);
    if (validation != null) return validation;

    final existing = await _clauseRepository.findById(clauseId);
    if (existing == null || existing.contractId != contractId) {
      return ContractClauseOperationResult.notFound();
    }

    final now = _clock();
    final updated = existing.copyWith(
      title: title.trim(),
      content: content.trim(),
      editedFromLibrary: existing.isFromLibrary,
      createdAt: existing.createdAt,
      updatedAt: now,
    );

    try {
      await _clauseRepository.update(updated);
      return ContractClauseOperationResult.success(updated);
    } catch (_) {
      return ContractClauseOperationResult.failure();
    }
  }

  Future<ContractClauseOperationResult> removeClause({
    required String contractId,
    required String clauseId,
  }) async {
    final guard = await _guardEditable(contractId);
    if (guard != null) return guard;

    final existing = await _clauseRepository.findById(clauseId);
    if (existing == null || existing.contractId != contractId) {
      return ContractClauseOperationResult.notFound();
    }

    try {
      await _clauseRepository.delete(clauseId);
      await _renumber(contractId);
      return ContractClauseOperationResult.success(existing);
    } catch (_) {
      return ContractClauseOperationResult.failure();
    }
  }

  /// Move uma cláusula para cima ou para baixo na ordem do contrato.
  Future<ContractClauseOperationResult> moveClause({
    required String contractId,
    required String clauseId,
    required int targetPosition,
  }) async {
    final guard = await _guardEditable(contractId);
    if (guard != null) return guard;

    final clauses = await _clauseRepository.listByContractId(contractId);
    if (clauses.isEmpty) return ContractClauseOperationResult.notFound();

    final index = clauses.indexWhere((clause) => clause.id == clauseId);
    if (index < 0) return ContractClauseOperationResult.notFound();

    final targetIndex = targetPosition - 1;
    if (targetIndex < 0 || targetIndex >= clauses.length) {
      return ContractClauseOperationResult.validationFailed(const [
        'Posição fora do intervalo.',
      ]);
    }
    if (targetIndex == index) {
      return ContractClauseOperationResult.successAll(clauses);
    }

    final reordered = List<ContractClause>.from(clauses);
    final moved = reordered.removeAt(index);
    reordered.insert(targetIndex, moved);

    for (var i = 0; i < reordered.length; i++) {
      reordered[i] = reordered[i].copyWith(position: i + 1);
    }

    try {
      await _clauseRepository.replaceOrder(
        contractId: contractId,
        clauses: reordered,
      );
      return ContractClauseOperationResult.successAll(reordered);
    } catch (_) {
      return ContractClauseOperationResult.failure();
    }
  }

  Future<ContractClauseOperationResult?> _guardEditable(
    String contractId,
  ) async {
    final contract = await _contractRepository.findById(contractId);
    if (contract == null) {
      return ContractClauseOperationResult.contractNotFound();
    }
    if (ContractClauseEditPolicy.isFrozen(contract.status)) {
      return ContractClauseOperationResult.contractFrozen();
    }
    if (!ContractClauseEditPolicy.isEditable(contract.status)) {
      return ContractClauseOperationResult.contractNotEditable();
    }
    return null;
  }

  ContractClauseOperationResult? _validateContent(
    String title,
    String content,
  ) {
    final errors = <String>[];
    if (title.trim().isEmpty) {
      errors.add('Informe o título da cláusula.');
    }
    if (content.trim().isEmpty) {
      errors.add('Informe o conteúdo da cláusula.');
    }
    if (errors.isEmpty) return null;
    return ContractClauseOperationResult.validationFailed(errors);
  }

  Future<void> _renumber(String contractId) async {
    final clauses = await _clauseRepository.listByContractId(contractId);
    for (var i = 0; i < clauses.length; i++) {
      if (clauses[i].position == i + 1) continue;
      await _clauseRepository.update(clauses[i].copyWith(position: i + 1));
    }
  }
}

/// Fonte de dados mínima de uma cláusula da biblioteca no momento da cópia.
class ContractClauseLibraryItemSource {
  const ContractClauseLibraryItemSource({
    required this.id,
    required this.title,
    required this.content,
    this.active = true,
  });

  final String id;
  final String title;
  final String content;
  final bool active;
}
