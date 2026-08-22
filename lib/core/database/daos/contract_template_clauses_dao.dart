part of '../app_database.dart';

@DriftAccessor(tables: [ContractTemplateClauses])
class ContractTemplateClausesDao extends DatabaseAccessor<AppDatabase>
    with _$ContractTemplateClausesDaoMixin {
  ContractTemplateClausesDao(super.db);

  Future<List<ContractTemplateClauseRow>> getByTemplateId(String templateId) {
    return (select(contractTemplateClauses)
          ..where((row) => row.templateId.equals(templateId))
          ..orderBy([(row) => OrderingTerm.asc(row.position)]))
        .get();
  }

  Future<void> insertRow(ContractTemplateClausesCompanion row) {
    return into(contractTemplateClauses).insert(row);
  }

  Future<void> deleteByTemplateId(String templateId) {
    return (delete(contractTemplateClauses)
          ..where((row) => row.templateId.equals(templateId)))
        .go();
  }
}
