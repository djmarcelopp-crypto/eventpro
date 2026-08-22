import 'package:drift/drift.dart';

/// Tabelas do domínio de Contratos congeladas na schemaVersion 17 (CONTRATOS
/// FASE 2 — antes da adição de `applicability` e `summary` na biblioteca de
/// cláusulas). Fotografia real das definições de v17 para testar a migração
/// v17 -> v18.
@DataClassName('LegacyContractClauseLibraryRow')
class LegacyContractClauseLibrary extends Table {
  @override
  String get tableName => 'contract_clause_library';

  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get content => text()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();
  IntColumn get position => integer()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LegacyContractClauseRow')
class LegacyContractClauses extends Table {
  @override
  String get tableName => 'contract_clauses';

  TextColumn get id => text()();
  TextColumn get contractId => text().references(
        LegacyContracts,
        #id,
        onDelete: KeyAction.cascade,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get sourceLibraryId => text().nullable().references(
        LegacyContractClauseLibrary,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();
  IntColumn get position => integer()();
  TextColumn get title => text()();
  TextColumn get content => text()();
  BoolColumn get editedFromLibrary =>
      boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LegacyContractRow')
class LegacyContracts extends Table {
  @override
  String get tableName => 'contracts';

  TextColumn get id => text()();
  TextColumn get quoteId => text().references(
        LegacyQuotes,
        #id,
        onDelete: KeyAction.restrict,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get templateId => text().nullable().references(
        LegacyContractTemplates,
        #id,
        onDelete: KeyAction.setNull,
        onUpdate: KeyAction.cascade,
      )();
  TextColumn get contractNumber => text()();
  TextColumn get status => text()();
  IntColumn get generatedAt => integer().nullable()();
  IntColumn get sentAt => integer().nullable()();
  IntColumn get signedAt => integer().nullable()();
  IntColumn get expiresAt => integer().nullable()();
  TextColumn get filePath => text().nullable()();
  TextColumn get notes => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LegacyContractTemplateRow')
class LegacyContractTemplates extends Table {
  @override
  String get tableName => 'contract_templates';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  BoolColumn get active => boolean()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('LegacyQuoteRow')
class LegacyQuotes extends Table {
  @override
  String get tableName => 'quotes';

  TextColumn get id => text()();
  TextColumn get number => text()();
  TextColumn get status => text()();
  IntColumn get subtotalCents => integer()();
  IntColumn get discountCents => integer()();
  IntColumn get freightCents => integer()();
  IntColumn get totalCents => integer()();
  TextColumn get validUntil => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get internalNotes => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant(1))();
  TextColumn get responsibleName => text().nullable()();
  TextColumn get paymentTerms => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get approvedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
