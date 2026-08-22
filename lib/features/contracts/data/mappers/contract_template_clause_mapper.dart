import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';

abstract class ContractTemplateClauseMapper {
  static ContractTemplateClause toDomain(ContractTemplateClauseRow row) {
    return ContractTemplateClause(
      templateId: row.templateId,
      libraryClauseId: row.libraryClauseId,
      position: row.position,
      isMandatory: row.isMandatory,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
    );
  }

  static ContractTemplateClausesCompanion toInsertCompanion(
    ContractTemplateClause clause,
  ) {
    return ContractTemplateClausesCompanion.insert(
      id: '${clause.templateId}__${clause.libraryClauseId}__${clause.position}',
      templateId: clause.templateId,
      libraryClauseId: clause.libraryClauseId,
      position: clause.position,
      isMandatory: Value(clause.isMandatory),
      createdAt: TimestampConverter.toUtcMillis(clause.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(clause.updatedAt),
    );
  }
}
