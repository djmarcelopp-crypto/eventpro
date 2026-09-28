import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contract_clause.dart';
import '../models/contract_clause_applicability.dart';
import '../models/contract_clause_library_item.dart';
import '../models/contract_clause_library_operation_result.dart';
import '../models/contract_clause_operation_result.dart';
import '../utils/contract_clause_library_service.dart';
import '../utils/contract_clause_service.dart';
import '../utils/contract_recommended_clauses_resolver.dart';
import 'contract_clause_library_service_provider.dart';
import 'contract_clause_service_provider.dart';

/// Cláusulas de um contrato (por contractId). Riverpod 3 family: o id é
/// injetado via construtor do notifier.
class ContractClauseNotifier extends AsyncNotifier<List<ContractClause>> {
  ContractClauseNotifier(this.contractId);

  final String contractId;

  ContractClauseService get _service => ref.read(contractClauseServiceProvider);

  @override
  Future<List<ContractClause>> build() {
    return _service.listByContractId(contractId);
  }

  Future<ContractClauseOperationResult> addSpecificClause({
    required String title,
    required String content,
  }) async {
    final result = await _service.addSpecificClause(
      contractId: contractId,
      title: title,
      content: content,
    );
    if (result.isSuccess) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseOperationResult> addFromLibrary({
    required String libraryItemId,
  }) async {
    final library = ref
        .read(contractClauseLibraryProvider)
        .when(
          data: (items) => items,
          loading: () => const <ContractClauseLibraryItem>[],
          error: (_, __) => const <ContractClauseLibraryItem>[],
        );
    final item = library.where((i) => i.id == libraryItemId).firstOrNull;
    if (item == null) {
      return ContractClauseOperationResult.libraryItemNotFound();
    }
    final result = await _service.addFromLibrary(
      contractId: contractId,
      libraryItem: ContractClauseLibraryItemSource(
        id: item.id,
        title: item.title,
        content: item.content,
        active: item.active,
      ),
    );
    if (result.isSuccess) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseOperationResult> updateClause({
    required String clauseId,
    required String title,
    required String content,
  }) async {
    final result = await _service.updateClause(
      contractId: contractId,
      clauseId: clauseId,
      title: title,
      content: content,
    );
    if (result.isSuccess) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseOperationResult> removeClause(String clauseId) async {
    final result = await _service.removeClause(
      contractId: contractId,
      clauseId: clauseId,
    );
    if (result.isSuccess) {
      await reload();
    }
    return result;
  }

  /// Adiciona as cláusulas recomendadas resolvidas ao contrato (cópia
  /// independente, sem duplicação das já persistidas).
  Future<ContractClauseOperationResult> addRecommendedClauses(
    List<RecommendedClauseSource> sources,
  ) async {
    final result = await _service.addRecommendedClauses(
      contractId: contractId,
      sources: sources,
    );
    if (result.isSuccess) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseOperationResult> moveClause({
    required String clauseId,
    required int targetPosition,
  }) async {
    final result = await _service.moveClause(
      contractId: contractId,
      clauseId: clauseId,
      targetPosition: targetPosition,
    );
    if (result.isSuccess) {
      await reload();
    }
    return result;
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _service.listByContractId(contractId));
  }
}

final contractClauseProvider =
    AsyncNotifierProvider.family<
      ContractClauseNotifier,
      List<ContractClause>,
      String
    >(ContractClauseNotifier.new);

/// Biblioteca de cláusulas.
class ContractClauseLibraryNotifier
    extends AsyncNotifier<List<ContractClauseLibraryItem>> {
  ContractClauseLibraryService get _service =>
      ref.read(contractClauseLibraryServiceProvider);

  @override
  Future<List<ContractClauseLibraryItem>> build() {
    return _service.listAll();
  }

  ContractClauseLibraryItem? findById(String id) {
    final current = state.value;
    if (current == null) return null;
    for (final item in current) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<ContractClauseLibraryOperationResult> addItem({
    required String title,
    required String content,
    String? summary,
    ContractClauseApplicability applicability =
        ContractClauseApplicability.todos,
  }) async {
    final result = await _service.create(
      title: title,
      content: content,
      summary: summary,
      applicability: applicability,
    );
    if (result.isSuccess && result.item != null) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseLibraryOperationResult> updateItem({
    required String id,
    required String title,
    required String content,
    String? summary,
    ContractClauseApplicability? applicability,
  }) async {
    final result = await _service.update(
      id: id,
      title: title,
      content: content,
      summary: summary,
      applicability: applicability,
    );
    if (result.isSuccess && result.item != null) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseLibraryOperationResult> setActive({
    required String id,
    required bool active,
  }) async {
    final result = await _service.setActive(id: id, active: active);
    if (result.isSuccess && result.item != null) {
      await reload();
    }
    return result;
  }

  Future<ContractClauseLibraryOperationResult> deleteItem(String id) async {
    final result = await _service.delete(id);
    if (result.isDeleted) {
      await reload();
    }
    return result;
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_service.listAll);
  }
}

final contractClauseLibraryProvider =
    AsyncNotifierProvider<
      ContractClauseLibraryNotifier,
      List<ContractClauseLibraryItem>
    >(ContractClauseLibraryNotifier.new);
