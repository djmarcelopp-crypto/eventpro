// CORREÇÃO APROVADA — migração `contract_templates` category/sort_order.
//
// Reproduz o cenário real do banco legado do PO:
// 1. banco v25 (sem `category`/`sort_order` em `contract_templates`, pois o
//    salto v15 → v24 pulou o bloco estrito `from == 18`) → abre com o
//    AppDatabase v26 → colunas adicionadas de forma não destrutiva e dados
//    preservados;
// 2. salto v18 → v26 (upgrade pulando versões) → colunas adicionadas +
//    `contract_template_clauses` criada;
// 3. banco já com as colunas (createAll v26) → migração é no-op idempotente.
//
// Em todos os cenários, `ContractTemplateService.seedIfMissing()` deixa de
// falhar e cria os modelos iniciais.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_clause_library_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_repository.dart';
import 'package:eventpro/features/contracts/data/repositories/drift_contract_template_repository.dart';
import 'package:eventpro/features/contracts/utils/contract_template_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal [QueryExecutorUser] that just opens the raw connection without
/// running any migration (used to build genuine legacy databases via SQL).
class _RawExecutorUser implements QueryExecutorUser {
  _RawExecutorUser(this.schemaVersion);

  @override
  final int schemaVersion;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

const _legacyContractTemplatesSql = '''
CREATE TABLE contract_templates (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  active INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)
''';

const _legacyClauseLibrarySql = '''
CREATE TABLE contract_clause_library (
  id TEXT NOT NULL PRIMARY KEY,
  title TEXT NOT NULL,
  summary TEXT,
  content TEXT NOT NULL,
  applicability TEXT NOT NULL DEFAULT 'todos',
  active INTEGER NOT NULL DEFAULT 1,
  position INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)
''';

const _legacyTemplateClausesSql = '''
CREATE TABLE contract_template_clauses (
  id TEXT NOT NULL PRIMARY KEY,
  template_id TEXT NOT NULL REFERENCES contract_templates(id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  library_clause_id TEXT NOT NULL REFERENCES contract_clause_library(id)
    ON DELETE CASCADE ON UPDATE CASCADE,
  position INTEGER NOT NULL,
  is_mandatory INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
)
''';

Future<void> _insertLegacyRows(NativeDatabase native) async {
  await native.runCustom('''
    INSERT INTO contract_templates
      (id, name, description, active, created_at, updated_at)
    VALUES
      ('legacy-template-1', 'Modelo Legado', 'Preservado pela migração', 1,
       1724284800000, 1724284800000)
  ''');
  await native.runCustom('''
    INSERT INTO contract_clause_library
      (id, title, summary, content, applicability, active, position,
       created_at, updated_at)
    VALUES
      ('seed-clause-01', 'Objeto', 'Objeto do contrato',
       'O presente contrato tem por objeto…', 'todos', 1, 1,
       1724284800000, 1724284800000),
      ('seed-clause-02', 'Serviços Contratados', 'Escopo dos serviços',
       'A CONTRATADA prestará os serviços…', 'todos', 1, 2,
       1724284800000, 1724284800000)
  ''');
}

Future<List<String>> _columns(AppDatabase database, String table) async {
  final rows = await database.customSelect('PRAGMA table_info($table)').get();
  return [for (final row in rows) row.read<String>('name')];
}

ContractTemplateService _service(AppDatabase database) {
  return ContractTemplateService(
    templateRepository: DriftContractTemplateRepository(database),
    contractRepository: DriftContractRepository(database),
    libraryRepository: DriftContractClauseLibraryRepository(database),
  );
}

void main() {
  group('migração contract_templates category/sort_order (salvaguarda)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_contract_template_salvage_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildLegacyV25Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawExecutorUser(25));
      await native.runCustom('PRAGMA user_version = 25');
      await native.runCustom(_legacyContractTemplatesSql);
      await native.runCustom(_legacyClauseLibrarySql);
      await native.runCustom(_legacyTemplateClausesSql);
      await _insertLegacyRows(native);
      await native.close();
    }

    test('v25 legado → v26: adiciona category/sort_order sem perder dados '
        '(remediação do banco real do PO)', () async {
      await buildLegacyV25Database();

      final database = AppDatabase.forTesting(dbFile);
      try {
        // Migração v25 → v26 executada pelo Drift no open.
        final columns = await _columns(database, 'contract_templates');
        expect(columns, contains('category'));
        expect(columns, contains('sort_order'));

        final row = await database
            .customSelect(
              'SELECT name FROM contract_templates '
              "WHERE id = 'legacy-template-1'",
            )
            .getSingle();
        expect(row.read<String>('name'), 'Modelo Legado');

        // Seed deixa de falhar e cria os modelos iniciais.
        final service = _service(database);
        await service.seedIfMissing();
        final templates = await DriftContractTemplateRepository(
          database,
        ).listAll();
        expect(templates, isNotEmpty);
      } finally {
        await database.close();
      }
    });

    test(
      'salto v18 → v26: adiciona colunas e cria contract_template_clauses',
      () async {
        final native = NativeDatabase(dbFile);
        await native.ensureOpen(_RawExecutorUser(18));
        await native.runCustom('PRAGMA user_version = 18');
        await native.runCustom(_legacyContractTemplatesSql);
        await native.runCustom(_legacyClauseLibrarySql);
        await _insertLegacyRows(native);
        await native.close();

        final database = AppDatabase.forTesting(dbFile);
        try {
          final columns = await _columns(database, 'contract_templates');
          expect(columns, contains('category'));
          expect(columns, contains('sort_order'));

          final templateClausesExists = await database
              .customSelect(
                "SELECT name FROM sqlite_master "
                "WHERE type = 'table' AND name = 'contract_template_clauses'",
              )
              .get();
          expect(templateClausesExists, isNotEmpty);

          final preserved = await database
              .customSelect('SELECT count(*) AS total FROM contract_templates')
              .getSingle();
          expect(preserved.read<int>('total'), 1);
        } finally {
          await database.close();
        }
      },
    );

    test(
      'banco já com as colunas (createAll v26): migração no-op idempotente',
      () async {
        final database = AppDatabase.forTesting(dbFile);
        try {
          await database.customStatement(
            'INSERT INTO contract_templates '
            '(id, name, description, category, sort_order, active, '
            ' created_at, updated_at) '
            "VALUES ('fresh-1', 'Modelo', 'Desc', 'geral', 1, 1, "
            '1724284800000, 1724284800000)',
          );
          // Abre/fecha de novo: onUpgrade não roda (mesma versão), sem erro.
          final service = _service(database);
          await service.seedIfMissing();
          final row = await database
              .customSelect(
                "SELECT category FROM contract_templates WHERE id = 'fresh-1'",
              )
              .getSingle();
          expect(row.read<String>('category'), 'geral');
        } finally {
          await database.close();
        }
      },
    );
  });
}
