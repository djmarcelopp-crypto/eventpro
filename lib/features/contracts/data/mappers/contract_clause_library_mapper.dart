import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';

abstract class ContractClauseLibraryMapper {
  static ContractClauseLibraryItem toDomain(ContractClauseLibraryRow row) {
    return ContractClauseLibraryItem(
      id: row.id,
      title: row.title,
      content: row.content,
      summary: row.summary,
      applicability: ContractClauseApplicability.fromStorage(
        row.applicability,
      ),
      active: row.active,
      position: row.position,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
    );
  }

  static ContractClauseLibraryCompanion toInsertCompanion(
    ContractClauseLibraryItem item,
  ) {
    return ContractClauseLibraryCompanion.insert(
      id: item.id,
      title: item.title,
      content: item.content,
      summary: Value(item.summary),
      applicability: Value(item.applicability.storageKey),
      active: Value(item.active),
      position: item.position,
      createdAt: TimestampConverter.toUtcMillis(item.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(item.updatedAt),
    );
  }

  static ContractClauseLibraryCompanion toUpdateCompanion(
    ContractClauseLibraryItem item,
  ) {
    return toInsertCompanion(item);
  }
}
