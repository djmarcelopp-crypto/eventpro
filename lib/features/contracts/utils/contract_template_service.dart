import 'package:uuid/uuid.dart';

import '../data/contract_template_seed.dart';
import '../data/repositories/contract_clause_library_repository.dart';
import '../data/repositories/contract_repository.dart';
import '../data/repositories/contract_template_repository.dart';
import '../models/contract_template.dart';
import '../models/contract_template_clause.dart';
import '../models/contract_template_operation_result.dart';
import 'contract_template_validator.dart';

/// Coordinates validation and persistence for [ContractTemplate] writes.
///
/// O modelo carrega consigo a lista ordenada de cláusulas
/// ([ContractTemplate.clauses]); criar/atualizar um modelo persiste também
/// essas referências à biblioteca. O modelo NUNCA duplica o texto jurídico.
class ContractTemplateService {
  ContractTemplateService({
    required this._templateRepository,
    required this._contractRepository,
    required this._libraryRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  final ContractTemplateRepository _templateRepository;
  final ContractRepository _contractRepository;
  final ContractClauseLibraryRepository _libraryRepository;
  final DateTime Function() _clock;

  Future<ContractTemplateOperationResult> create(ContractTemplate draft) async {
    final normalizedName = draft.name.trim();
    final fieldsResult = ContractTemplateValidator.validateFields(
      name: normalizedName,
    );
    if (!fieldsResult.isValid) {
      return ContractTemplateOperationResult.validationFailed(
        fieldsResult.errors,
      );
    }

    if (await _hasDuplicateName(normalizedName)) {
      return ContractTemplateOperationResult.duplicateName();
    }

    final now = _clock();
    final id = _uuid.v7();
    final template = draft.copyWith(
      id: id,
      name: normalizedName,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _templateRepository.insert(_withTemplateIdOnClauses(template, id));
      return ContractTemplateOperationResult.success(
        _withTemplateIdOnClauses(template, id),
      );
    } catch (_) {
      return ContractTemplateOperationResult.failure();
    }
  }

  Future<ContractTemplateOperationResult> update(
    ContractTemplate template,
  ) async {
    final existing = await _templateRepository.findById(template.id);
    if (existing == null) {
      return ContractTemplateOperationResult.notFound();
    }

    final normalizedName = template.name.trim();
    final fieldsResult = ContractTemplateValidator.validateFields(
      name: normalizedName,
    );
    if (!fieldsResult.isValid) {
      return ContractTemplateOperationResult.validationFailed(
        fieldsResult.errors,
      );
    }

    if (await _hasDuplicateName(normalizedName, excludingId: existing.id)) {
      return ContractTemplateOperationResult.duplicateName();
    }

    final now = _clock();
    final updated = template.copyWith(
      id: existing.id,
      name: normalizedName,
      createdAt: existing.createdAt,
      updatedAt: now,
    );

    try {
      await _templateRepository.update(
        _withTemplateIdOnClauses(updated, existing.id),
      );
      return ContractTemplateOperationResult.success(
        _withTemplateIdOnClauses(updated, existing.id),
      );
    } catch (_) {
      return ContractTemplateOperationResult.failure();
    }
  }

  /// Duplica um modelo: novo id, nome com sufixo "(cópia)", cláusulas
  /// copiadas por referência e status ativo.
  Future<ContractTemplateOperationResult> duplicate(String id) async {
    final existing = await _templateRepository.findById(id);
    if (existing == null) {
      return ContractTemplateOperationResult.notFound();
    }

    final now = _clock();
    final copyId = _uuid.v7();
    final name = await _uniqueCopyName(existing.name);
    final copy = ContractTemplate(
      id: copyId,
      name: name,
      description: existing.description,
      active: true,
      category: existing.category,
      sortOrder: existing.sortOrder + 1,
      clauses: [
        for (final clause in existing.clauses)
          ContractTemplateClause(
            templateId: copyId,
            libraryClauseId: clause.libraryClauseId,
            position: clause.position,
            isMandatory: clause.isMandatory,
            createdAt: now,
            updatedAt: now,
          ),
      ],
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _templateRepository.insert(copy);
      return ContractTemplateOperationResult.success(copy);
    } catch (_) {
      return ContractTemplateOperationResult.failure();
    }
  }

  Future<ContractTemplateOperationResult> activate(String id) async {
    return _setActive(id, active: true);
  }

  Future<ContractTemplateOperationResult> deactivate(String id) async {
    return _setActive(id, active: false);
  }

  Future<ContractTemplateOperationResult> delete(String id) async {
    final existing = await _templateRepository.findById(id);
    if (existing == null) {
      return ContractTemplateOperationResult.notFound();
    }

    final contracts = await _contractRepository.listAll();
    final usageCount = contracts
        .where((contract) => contract.templateId == id)
        .length;
    if (usageCount > 0) {
      return ContractTemplateOperationResult.blockedByUsage(
        blockingContractCount: usageCount,
      );
    }

    try {
      await _templateRepository.delete(id);
      return ContractTemplateOperationResult.deleted();
    } catch (_) {
      return ContractTemplateOperationResult.failure();
    }
  }

  /// Seed idempotente dos 6 modelos iniciais.
  ///
  /// Para cada modelo do [ContractTemplateSeed], insere somente se ainda não
  /// existir um modelo com o mesmo id (estável). As cláusulas referenciadas
  /// são resolvidas contra a biblioteca atual — referências ausentes são
  /// ignoradas, nunca quebrando o seed.
  ///
  /// Para modelos já existentes, realinha a obrigatoriedade das cláusulas do
  /// seed (cláusula 14 "USO DE IMAGEM" é OPCIONAL por padrão).
  Future<void> seedIfMissing() async {
    final library = await _libraryRepository.listAll();
    final byId = {for (final item in library) item.id: item};
    final now = _clock();

    for (final seed in ContractTemplateSeed.items) {
      final existing = await _templateRepository.findById(seed.id);
      if (existing == null) {
        final clauses = <ContractTemplateClause>[];
        for (final libraryId in seed.clauseLibraryIds) {
          if (!byId.containsKey(libraryId)) continue;
          clauses.add(
            ContractTemplateClause(
              templateId: seed.id,
              libraryClauseId: libraryId,
              position: clauses.length + 1,
              isMandatory: !seed.optionalClauseIds.contains(libraryId),
              createdAt: now,
              updatedAt: now,
            ),
          );
        }

        await _templateRepository.insert(
          ContractTemplate(
            id: seed.id,
            name: seed.name,
            description: seed.description,
            category: seed.category,
            sortOrder: seed.sortOrder,
            active: true,
            clauses: clauses,
            createdAt: now,
            updatedAt: now,
          ),
        );
      } else {
        await _alignSeedMandatory(existing, seed);
      }
    }
  }

  /// Recalcula a obrigatoriedade das cláusulas do seed em modelos já
  /// existentes (idempotente): a cláusula 14 (USO DE IMAGEM) é opcional por
  /// padrão. NÃO altera composição nem contratação de novos modelos.
  Future<void> _alignSeedMandatory(
    ContractTemplate template,
    ContractTemplateSeedItem seed,
  ) async {
    if (seed.optionalClauseIds.isEmpty) return;

    var changed = false;
    final clauses = <ContractTemplateClause>[];
    for (final clause in template.clauses) {
      if (seed.optionalClauseIds.contains(clause.libraryClauseId) &&
          clause.isMandatory) {
        clauses.add(clause.copyWith(isMandatory: false));
        changed = true;
      } else {
        clauses.add(clause);
      }
    }
    if (!changed) return;

    final now = _clock();
    try {
      await _templateRepository.update(
        template.copyWith(clauses: clauses, updatedAt: now),
      );
    } catch (_) {
      // Seed nunca quebra o bootstrap: falha de alinhamento é ignorada.
    }
  }

  Future<ContractTemplateOperationResult> _setActive(
    String id, {
    required bool active,
  }) async {
    final existing = await _templateRepository.findById(id);
    if (existing == null) {
      return ContractTemplateOperationResult.notFound();
    }

    final now = _clock();
    final updated = existing.copyWith(active: active, updatedAt: now);
    try {
      await _templateRepository.update(updated);
      return ContractTemplateOperationResult.success(updated);
    } catch (_) {
      return ContractTemplateOperationResult.failure();
    }
  }

  Future<bool> _hasDuplicateName(String name, {String? excludingId}) async {
    final all = await _templateRepository.listAll();
    final needle = name.toLowerCase();
    return all.any(
      (template) =>
          template.id != excludingId &&
          template.name.trim().toLowerCase() == needle,
    );
  }

  Future<String> _uniqueCopyName(String baseName) async {
    final existing = await _templateRepository.listAll();
    final used = {
      for (final template in existing) template.name.trim().toLowerCase(),
    };
    if (!used.contains('${baseName.toLowerCase()} (cópia)')) {
      return '$baseName (cópia)';
    }
    var suffix = 2;
    while (used.contains('$baseName (cópia $suffix)'.toLowerCase())) {
      suffix++;
    }
    return '$baseName (cópia $suffix)';
  }

  ContractTemplate _withTemplateIdOnClauses(
    ContractTemplate template,
    String templateId,
  ) {
    if (template.clauses.isEmpty) return template;
    return template.copyWith(
      clauses: [
        for (final clause in template.clauses)
          clause.copyWith(templateId: templateId),
      ],
    );
  }
}
