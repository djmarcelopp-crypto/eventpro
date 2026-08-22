import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_template_clause_mapper.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_template_mapper.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_template_repository.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';

/// Drift-backed persistence for [ContractTemplate].
///
/// O modelo carrega consigo as cláusulas ordenadas ([ContractTemplateClause]):
/// `listAll`/`findById` hidratam as referências à biblioteca e
/// `insert`/`update`/`delete` mantêm as linhas de `contract_template_clauses`
/// consistentes.
class DriftContractTemplateRepository implements ContractTemplateRepository {
  DriftContractTemplateRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<ContractTemplate>> listAll() async {
    final rows = await _database.contractTemplatesDao.getAllOrdered();
    final templates = <ContractTemplate>[];
    for (final row in rows) {
      templates.add(await _hydrate(row));
    }
    return templates;
  }

  @override
  Future<ContractTemplate?> findById(String id) async {
    final row = await _database.contractTemplatesDao.getById(id);
    if (row == null) return null;
    return _hydrate(row);
  }

  @override
  Future<void> insert(ContractTemplate template) async {
    await _database.contractTemplatesDao.insertRow(
      ContractTemplateMapper.toInsertCompanion(template),
    );
    if (template.clauses.isNotEmpty) {
      await _insertClauses(template.id, template.clauses);
    }
  }

  @override
  Future<void> update(ContractTemplate template) async {
    final updated = await _database.contractTemplatesDao.updateRow(
      ContractTemplateMapper.toUpdateCompanion(template),
    );
    if (!updated) {
      throw StateError('ContractTemplate not found for update: ${template.id}');
    }
    await _database.contractTemplateClausesDao.deleteByTemplateId(template.id);
    if (template.clauses.isNotEmpty) {
      await _insertClauses(template.id, template.clauses);
    }
  }

  @override
  Future<void> delete(String id) async {
    // A FK de contract_template_clauses usa cascade: apagar o modelo remove
    // as referências de cláusulas automaticamente.
    final deleted = await _database.contractTemplatesDao.deleteById(id);
    if (!deleted) {
      throw StateError('ContractTemplate not found for delete: $id');
    }
  }

  Future<ContractTemplate> _hydrate(ContractTemplateRow row) async {
    final clauseRows = await _database.contractTemplateClausesDao
        .getByTemplateId(row.id);
    final template = ContractTemplateMapper.toDomain(row);
    if (clauseRows.isEmpty) return template;
    return template.copyWith(
      clauses: clauseRows
          .map(ContractTemplateClauseMapper.toDomain)
          .toList(growable: false),
    );
  }

  Future<void> _insertClauses(
    String templateId,
    List<ContractTemplateClause> clauses,
  ) async {
    for (final clause in clauses) {
      await _database.contractTemplateClausesDao.insertRow(
        ContractTemplateClauseMapper.toInsertCompanion(
          clause.copyWith(templateId: templateId),
        ),
      );
    }
  }
}
