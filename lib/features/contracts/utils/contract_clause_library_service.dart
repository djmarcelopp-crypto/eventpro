import 'package:uuid/uuid.dart';

import '../data/contract_clause_library_seed.dart';
import '../data/repositories/contract_clause_library_repository.dart';
import '../models/contract_clause_applicability.dart';
import '../models/contract_clause_library_item.dart';
import '../models/contract_clause_library_operation_result.dart';

/// Orquestra a Biblioteca de Cláusulas: cadastro, edição, ativação/inativação,
/// busca, filtro por aplicabilidade e ordenação.
///
/// A biblioteca é uma fonte de cláusulas padrão. A aplicação ao contrato é
/// feita por CÓPIA via [ContractClauseService.addFromLibrary] — nunca por
/// referência.
class ContractClauseLibraryService {
  ContractClauseLibraryService({
    required ContractClauseLibraryRepository repository,
    DateTime Function()? clock,
  }) : _repository = repository,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final ContractClauseLibraryRepository _repository;
  final DateTime Function() _clock;

  Future<List<ContractClauseLibraryItem>> listAll() {
    return _repository.listAll();
  }

  Future<List<ContractClauseLibraryItem>> listActive() {
    return _repository.listActive();
  }

  Future<List<ContractClauseLibraryItem>> search(String query) async {
    final all = await _repository.listAll();
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return all;
    return all
        .where(
          (item) =>
              item.title.toLowerCase().contains(needle) ||
              item.content.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  /// Filtra por aplicabilidade. `null` ou [ContractClauseApplicability.todos]
  /// retorna todas as cláusulas.
  Future<List<ContractClauseLibraryItem>> listByApplicability(
    ContractClauseApplicability? applicability,
  ) async {
    final all = await _repository.listAll();
    if (applicability == null ||
        applicability == ContractClauseApplicability.todos) {
      return all;
    }
    return all
        .where((item) => item.applicability == applicability)
        .toList(growable: false);
  }

  /// Insere as 16 cláusulas iniciais quando a biblioteca está vazia.
  ///
  /// Idempotente: se já houver cláusulas cadastradas, nada é alterado. Usado
  /// no bootstrap da aplicação para garantir que um banco limpo já possua a
  /// biblioteca padrão.
  Future<void> seedIfEmpty() async {
    if ((await _repository.listAll()).isNotEmpty) return;
    for (final seed in ContractClauseLibrarySeed.items) {
      final now = _clock();
      await _repository.insert(
        ContractClauseLibraryItem(
          id: seed.id,
          title: seed.title,
          summary: seed.summary,
          content: seed.content,
          applicability: seed.applicability,
          active: true,
          position: seed.position,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  Future<ContractClauseLibraryOperationResult> create({
    required String title,
    required String content,
    String? summary,
    ContractClauseApplicability applicability =
        ContractClauseApplicability.todos,
  }) async {
    final validation = _validate(title, content);
    if (validation != null) return validation;

    final now = _clock();
    final item = ContractClauseLibraryItem(
      id: _uuid.v7(),
      title: title.trim(),
      content: content.trim(),
      summary: _normalizedSummary(summary),
      applicability: applicability,
      position: await _repository.nextPosition(),
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _repository.insert(item);
      return ContractClauseLibraryOperationResult.success(item);
    } catch (_) {
      return ContractClauseLibraryOperationResult.failure();
    }
  }

  Future<ContractClauseLibraryOperationResult> update({
    required String id,
    required String title,
    required String content,
    String? summary,
    ContractClauseApplicability? applicability,
  }) async {
    final existing = await _repository.findById(id);
    if (existing == null) {
      return ContractClauseLibraryOperationResult.notFound();
    }

    final validation = _validate(title, content);
    if (validation != null) return validation;

    final now = _clock();
    final updated = existing.copyWith(
      title: title.trim(),
      content: content.trim(),
      summary: _normalizedSummary(summary),
      applicability: applicability ?? existing.applicability,
      createdAt: existing.createdAt,
      updatedAt: now,
    );

    try {
      await _repository.update(updated);
      return ContractClauseLibraryOperationResult.success(updated);
    } catch (_) {
      return ContractClauseLibraryOperationResult.failure();
    }
  }

  Future<ContractClauseLibraryOperationResult> setActive({
    required String id,
    required bool active,
  }) async {
    final existing = await _repository.findById(id);
    if (existing == null) {
      return ContractClauseLibraryOperationResult.notFound();
    }

    final now = _clock();
    final updated = existing.copyWith(
      active: active,
      createdAt: existing.createdAt,
      updatedAt: now,
    );

    try {
      await _repository.update(updated);
      return ContractClauseLibraryOperationResult.success(updated);
    } catch (_) {
      return ContractClauseLibraryOperationResult.failure();
    }
  }

  /// Exclusão definitiva da biblioteca. Cláusulas já copiadas para contratos
  /// permanecem intactas (a FK usa `set null` na origem).
  Future<ContractClauseLibraryOperationResult> delete(String id) async {
    final existing = await _repository.findById(id);
    if (existing == null) {
      return ContractClauseLibraryOperationResult.notFound();
    }

    try {
      await _repository.delete(id);
      return ContractClauseLibraryOperationResult.deleted(existing);
    } catch (_) {
      return ContractClauseLibraryOperationResult.failure();
    }
  }

  ContractClauseLibraryOperationResult? _validate(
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
    return ContractClauseLibraryOperationResult.validationFailed(errors);
  }

  String? _normalizedSummary(String? summary) {
    final value = summary?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }
}
