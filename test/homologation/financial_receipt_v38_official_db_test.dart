// VERIFICAÇÃO DE MIGRAÇÃO v37 -> v38 SOBRE UMA CÓPIA DO BANCO OFICIAL.
//
// Este teste NUNCA abre o banco oficial: copia o arquivo para um diretório
// temporário e migra SOMENTE a cópia. Ao final, confere que o SHA-256 do
// arquivo oficial continua exatamente o mesmo de antes.
//
// O que é verificado:
// 1. `user_version` 37 -> 38;
// 2. criação exclusiva das três tabelas de recibos (aditiva);
// 3. toda tabela/linha pré-existente com a MESMA contagem de linhas;
// 4. nenhuma linha inventada nas tabelas novas (sem backfill);
// 5. `PRAGMA integrity_check` = ok e `foreign_key_check` vazio;
// 6. reabrir o banco já migrado é idempotente.
//
// Roda apenas na máquina de homologação (o caminho do banco oficial é do
// macOS). Em outros ambientes o grupo é ignorado.
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

const _officialDbPath =
    '/Users/marcelodj/Library/Containers/com.example.eventpro/Data/'
    'Library/Application Support/com.example.eventpro/eventpro/db/'
    'eventpro.sqlite';

String _sha256Of(File file) => sha256.convert(file.readAsBytesSync()).toString();

Future<Map<String, int>> _rowCounts(AppDatabase db) async {
  final tables = await db
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      )
      .get();
  final counts = <String, int>{};
  for (final row in tables) {
    final name = row.read<String>('name');
    final count = await db
        .customSelect('SELECT COUNT(*) AS c FROM "$name"')
        .getSingle();
    counts[name] = count.read<int>('c');
  }
  return counts;
}

void main() {
  final official = File(_officialDbPath);

  group(
    'MIGRAÇÃO v37 -> v38 sobre cópia do banco oficial',
    () {
      late Directory tempDir;
      late File copy;
      late String officialShaBefore;

      setUp(() async {
        officialShaBefore = _sha256Of(official);
        tempDir = await Directory.systemTemp.createTemp('eventpro_v38_oficial_');
        copy = File('${tempDir.path}/eventpro.sqlite');
        official.copySync(copy.path);
      });

      tearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        expect(
          _sha256Of(official),
          officialShaBefore,
          reason: 'o banco oficial não pode ser tocado por esta verificação',
        );
      });

      test('migra, preserva todas as linhas e mantém a integridade', () async {
        final before = await _snapshotRaw(copy);
        expect(
          before.version,
          37,
          reason: 'a cópia do banco oficial deve estar na v37 antes do upgrade',
        );
        final countsBefore = before.counts;
        await before.close();

        final migrated = AppDatabase.forTesting(copy);
        addTearDown(migrated.close);

        // 1. versão.
        final version = await migrated
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 38);
        expect(migrated.schemaVersion, 38);

        // 2. tabelas novas presentes.
        final tables = await migrated
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name LIKE 'financial_receipt%' ORDER BY name",
            )
            .get();
        expect(
          tables.map((row) => row.read<String>('name')).toSet(),
          <String>{
            'financial_receipt_issues',
            'financial_receipt_number_sequences',
            'financial_receipts',
          },
        );

        // 3. nenhuma linha inventada.
        expect(await migrated.select(migrated.financialReceipts).get(), isEmpty);
        expect(
          await migrated.select(migrated.financialReceiptIssues).get(),
          isEmpty,
        );
        expect(
          await migrated
              .select(migrated.financialReceiptNumberSequences)
              .get(),
          isEmpty,
        );

        // 4. toda tabela pré-existente com a mesma contagem.
        final countsAfter = await _rowCounts(migrated);
        for (final entry in countsBefore.entries) {
          expect(
            countsAfter[entry.key],
            entry.value,
            reason: 'tabela "${entry.key}" mudou de tamanho na migração',
          );
        }
        final newTables = countsAfter.keys
            .where((name) => name.startsWith('financial_receipt'))
            .toSet();
        expect(
          newTables,
          <String>{
            'financial_receipt_issues',
            'financial_receipt_number_sequences',
            'financial_receipts',
          },
        );

        // 5. integridade referencial e estrutural.
        final integrity = await migrated
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.first, 'ok');
        expect(
          await migrated.customSelect('PRAGMA foreign_key_check').get(),
          isEmpty,
        );

        // 6. idempotência: reabrir o banco já migrado não altera nada.
        await migrated.close();
        final reopened = AppDatabase.forTesting(copy);
        addTearDown(reopened.close);
        final reopenedVersion = await reopened
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(reopenedVersion.read<int>('user_version'), 38);
        expect(await _rowCounts(reopened), countsAfter);
      });
    },
    skip: official.existsSync()
        ? false
        : 'banco oficial ausente nesta máquina (verificação é do macOS)',
  );
}

/// Abre a cópia SEM disparar migrations (o executor declara a versão corrente
/// do arquivo), apenas para fotografar tabelas e contagens ANTES do upgrade.
Future<_RawSnapshot> _snapshotRaw(File copy) async {
  final executor = NativeDatabase(copy);
  await executor.ensureOpen(_RawCurrentVersion());
  final versionRows = await executor.runSelect('PRAGMA user_version', const []);
  final tables = await executor.runSelect(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%' ORDER BY name",
    const [],
  );
  final counts = <String, int>{};
  for (final row in tables) {
    final name = row['name']! as String;
    final count = await executor.runSelect(
      'SELECT COUNT(*) AS c FROM "$name"',
      const [],
    );
    counts[name] = count.single['c']! as int;
  }
  return _RawSnapshot(
    executor,
    version: versionRows.single['user_version']! as int,
    counts: counts,
  );
}

class _RawCurrentVersion implements QueryExecutorUser {
  @override
  int get schemaVersion => 37;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

class _RawSnapshot {
  _RawSnapshot(this.executor, {required this.version, required this.counts});

  final QueryExecutor executor;
  final int version;
  final Map<String, int> counts;

  Future<void> close() => executor.close();
}
