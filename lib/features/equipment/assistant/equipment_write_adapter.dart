/// FASE 3 — real write surface of the Inventory module for the Agent Core.
///
/// Operation `update_equipment` changes the operational status and/or the owned
/// quantity of an item, delegating to the existing `EquipmentService.update`
/// (which owns field validation and the category rules). The record is read
/// back from the same repository before success is reported.
library;

import '../../assistant/domain/agent_core/agent_core.dart';
import '../models/equipment.dart';
import '../models/equipment_status.dart';
import '../models/equipment_write_result.dart';

const String _equipmentModule = 'equipment';

EquipmentStatus? _statusFrom(Object? raw) {
  final value = raw?.toString().toLowerCase().trim() ?? '';
  if (value.isEmpty) return null;
  return switch (value) {
    'available' || 'disponivel' || 'disponível' || 'livre' =>
      EquipmentStatus.available,
    'reserved' || 'reservado' => EquipmentStatus.reserved,
    'maintenance' || 'manutencao' || 'manutenção' => EquipmentStatus.maintenance,
    'inactive' || 'inativo' || 'desativado' => EquipmentStatus.inactive,
    _ => null,
  };
}

String? _text(Map<String, Object?> params, String key) {
  final value = params[key];
  if (value == null) return null;
  final trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}

int? _int(Map<String, Object?> params, String key) {
  final raw = params[key];
  if (raw == null) return null;
  if (raw is int) return raw;
  return int.tryParse(raw.toString().trim());
}

class EquipmentUpdateWritePort implements AgentModuleWritePort {
  EquipmentUpdateWritePort({
    required this.readAll,
    required this.readById,
    required this.update,
  });

  final Future<List<Equipment>> Function() readAll;
  final Future<Equipment?> Function(String id) readById;

  /// Delegates to `EquipmentService.update` — never re-validates by hand.
  final Future<EquipmentWriteResult> Function(Equipment equipment) update;

  @override
  String get operation => 'update_equipment';

  @override
  String get module => _equipmentModule;

  @override
  Future<AgentWritePreparation> prepare(Map<String, Object?> parameters) async {
    final status = _statusFrom(parameters['status']);
    final quantity = _int(parameters, 'totalQuantity');
    if (status == null && quantity == null) {
      return AgentWritePreparation.blocked(
        question: 'O que devo alterar nesse equipamento? '
            'O status ou a quantidade total?',
        missingSlots: const ['status'],
      );
    }
    if (parameters['status'] != null && status == null) {
      return AgentWritePreparation.blocked(
        question: 'Não reconheci esse status. '
            'Os válidos são: disponível, reservado, manutenção ou inativo.',
        missingSlots: const ['status'],
      );
    }
    if (quantity != null && quantity <= 0) {
      return AgentWritePreparation.blocked(
        question: 'A quantidade total precisa ser maior que zero. '
            'Qual é a quantidade correta?',
        missingSlots: const ['totalQuantity'],
      );
    }

    final target = await _resolve(parameters);
    if (target == null) {
      return AgentWritePreparation.blocked(
        question: 'Não encontrei esse equipamento no estoque. '
            'Pode me dizer o nome exato do item?',
        missingSlots: const ['equipmentNameContains'],
      );
    }

    final changes = <String>[
      if (status != null)
        'Status: "${target.status.label}" → "${status.label}"',
      if (quantity != null)
        'Quantidade total: ${target.totalQuantity} → $quantity',
    ];
    final parts = <String>[
      if (status != null) 'o status para "${status.label}"',
      if (quantity != null) 'a quantidade total para $quantity',
    ];
    return AgentWritePreparation(
      canProceed: true,
      summary: 'Vou atualizar "${target.name}": ${parts.join(' e ')}. '
          'Confirma?',
      preview: AgentWritePreview(
        operation: operation,
        module: module,
        targetId: target.id,
        parameters: parameters,
        changes: changes,
      ),
    );
  }

  @override
  Future<AgentWriteOutcome> execute(Map<String, Object?> parameters) async {
    final status = _statusFrom(parameters['status']);
    final quantity = _int(parameters, 'totalQuantity');
    if (status == null && quantity == null) {
      return AgentWriteOutcome.failure('nada para atualizar');
    }

    final target = await _resolve(parameters);
    if (target == null) {
      return AgentWriteOutcome.failure('equipamento não encontrado');
    }

    final updated = target.copyWith(
      status: status ?? target.status,
      totalQuantity: quantity ?? target.totalQuantity,
    );

    final EquipmentWriteResult result;
    try {
      result = await update(updated);
    } catch (_) {
      return AgentWriteOutcome.failure(
        'houve um erro ao atualizar o equipamento',
      );
    }
    if (!result.isSuccess) {
      return AgentWriteOutcome.failure(_failureReason(result));
    }

    final Equipment? readBack;
    try {
      readBack = await readById(target.id);
    } catch (_) {
      return AgentWriteOutcome.failure(
        'não foi possível confirmar a atualização do equipamento',
        written: true,
      );
    }
    if (readBack == null) {
      return AgentWriteOutcome.failure(
        'o equipamento não apareceu no estoque depois de atualizar',
        written: true,
      );
    }
    if ((status != null && readBack.status != status) ||
        (quantity != null && readBack.totalQuantity != quantity)) {
      return AgentWriteOutcome.failure(
        'o estoque não corresponde ao que foi combinado',
        written: true,
      );
    }
    return AgentWriteOutcome.verified(
      recordId: readBack.id,
      data: {
        'equipmentId': readBack.id,
        'name': readBack.name,
        'status': readBack.status.name,
        'totalQuantity': readBack.totalQuantity,
      },
    );
  }

  Future<Equipment?> _resolve(Map<String, Object?> parameters) async {
    final id = _text(parameters, 'equipmentId');
    if (id != null) return readById(id);
    final query = _text(parameters, 'equipmentNameContains');
    if (query == null) return null;
    final needle = query.toLowerCase();
    final all = await readAll();
    for (final item in all) {
      if (item.name.toLowerCase() == needle) return item;
    }
    for (final item in all) {
      if (item.name.toLowerCase().contains(needle)) return item;
    }
    return null;
  }

  static String _failureReason(EquipmentWriteResult result) =>
      switch (result.status) {
        EquipmentWriteStatus.validationFailed =>
          result.errors.isEmpty
              ? 'os dados do equipamento não passaram na validação'
              : result.errors.first,
        EquipmentWriteStatus.categoryNotFound =>
          'a categoria desse equipamento não existe mais',
        EquipmentWriteStatus.categoryInactive =>
          'a categoria desse equipamento está inativa',
        EquipmentWriteStatus.notFound => 'equipamento não encontrado',
        _ => 'o estoque não confirmou a atualização',
      };
}
