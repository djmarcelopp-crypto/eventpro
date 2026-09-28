import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/contract_repository.dart';
import '../models/contract.dart';
import '../models/contract_operation_result.dart';
import '../utils/contract_service.dart';
import '../utils/contract_workflow_service.dart';
import 'contract_repository_provider.dart';
import 'contract_service_provider.dart';
import 'contract_workflow_service_provider.dart';

class ContractNotifier extends AsyncNotifier<List<Contract>> {
  ContractRepository get _repository => ref.read(contractRepositoryProvider);
  ContractService get _service => ref.read(contractServiceProvider);
  ContractWorkflowService get _workflow =>
      ref.read(contractWorkflowServiceProvider);

  @override
  Future<List<Contract>> build() async => _repository.listAll();

  Contract? findById(String id) {
    final current = state.value;
    if (current == null) return null;
    for (final contract in current) {
      if (contract.id == id) return contract;
    }
    return null;
  }

  Future<void> reload() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_repository.listAll);
  }

  Future<ContractOperationResult> generateForQuote({
    required String quoteId,
    String? templateId,
    String notes = '',
  }) async {
    final created = await _service.create(
      quoteId: quoteId,
      templateId: templateId,
      notes: notes,
    );
    if (!created.isSuccess || created.contract == null) {
      return created;
    }
    final generated = await _workflow.generate(created.contract!.id);
    if (generated.isSuccess && generated.contract != null) {
      await _upsert(generated.contract!);
    }
    return generated;
  }

  Future<ContractOperationResult> cancelContract(String id) async {
    final result = await _workflow.cancel(id);
    if (result.isSuccess && result.contract != null) {
      await _upsert(result.contract!);
    }
    return result;
  }

  /// Exclui um contrato descartável (draft/generated/cancelled) respeitando os
  /// gates de negócio do [ContractService.delete]. Ao excluir, atualiza a
  /// lista local e invalida qualquer lista quote-scoped dependente.
  Future<ContractOperationResult> deleteContract(String id) async {
    final result = await _service.delete(id);
    if (result.isDeleted) {
      final current = state.value ?? const <Contract>[];
      state = AsyncValue.data(
        List.unmodifiable([
          for (final item in current)
            if (item.id != id) item,
        ]),
      );
    }
    return result;
  }

  Future<ContractOperationResult> markSent(String id) async {
    final result = await _workflow.markSent(id);
    if (result.isSuccess && result.contract != null) {
      await _upsert(result.contract!);
    }
    return result;
  }

  /// Registra a assinatura manual já realizada fora do sistema
  /// (`sent` → `signed`), persistindo [Contract.signedAt].
  ///
  /// Transição terminal: o documento é congelado. A elegibilidade é validada
  /// exclusivamente por [ContractWorkflowService] — nenhum gate é re-encodado
  /// aqui.
  Future<ContractOperationResult> markSigned(String id) async {
    final result = await _workflow.markSigned(id);
    if (result.isSuccess && result.contract != null) {
      await _upsert(result.contract!);
    }
    return result;
  }

  /// Registra o caminho do PDF gerado no contrato ([Contract.filePath]).
  Future<ContractOperationResult> saveFilePath(
    String id,
    String filePath,
  ) async {
    final result = await _service.applyFilePath(id: id, filePath: filePath);
    if (result.isSuccess && result.contract != null) {
      await _upsert(result.contract!);
    }
    return result;
  }

  /// Atualiza as observações do contrato — campo editável do próprio
  /// documento ([Contract.notes]). Não altera dados comerciais do orçamento.
  Future<ContractOperationResult> updateNotes(String id, String notes) async {
    final result = await _service.updateNotes(id: id, notes: notes);
    if (result.isSuccess && result.contract != null) {
      await _upsert(result.contract!);
    }
    return result;
  }

  Future<void> _upsert(Contract contract) async {
    final current = state.value ?? const <Contract>[];
    final exists = current.any((item) => item.id == contract.id);
    final next = exists
        ? [
            for (final item in current)
              if (item.id == contract.id) contract else item,
          ]
        : [contract, ...current];
    next.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    state = AsyncValue.data(List.unmodifiable(next));
  }
}

final contractProvider =
    AsyncNotifierProvider<ContractNotifier, List<Contract>>(
      ContractNotifier.new,
    );
