import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/contracts/models/contract_clause.dart';

abstract class ContractClauseMapper {
  static ContractClause toDomain(ContractClauseRow row) {
    return ContractClause(
      id: row.id,
      contractId: row.contractId,
      sourceLibraryId: row.sourceLibraryId,
      position: row.position,
      title: row.title,
      content: row.content,
      editedFromLibrary: row.editedFromLibrary,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
    );
  }

  static ContractClausesCompanion toInsertCompanion(ContractClause clause) {
    return ContractClausesCompanion.insert(
      id: clause.id,
      contractId: clause.contractId,
      sourceLibraryId: Value(clause.sourceLibraryId),
      position: clause.position,
      title: clause.title,
      content: clause.content,
      editedFromLibrary: Value(clause.editedFromLibrary),
      createdAt: TimestampConverter.toUtcMillis(clause.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(clause.updatedAt),
    );
  }

  static ContractClausesCompanion toUpdateCompanion(ContractClause clause) {
    return toInsertCompanion(clause);
  }
}
