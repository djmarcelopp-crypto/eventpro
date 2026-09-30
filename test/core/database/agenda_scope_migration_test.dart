// AGENDA — ESCOPO DO COMPROMISSO (v28 -> v29).
//
// Testa a migração real: um banco SQLite genuíno v28 (tabela `agenda_blocks`
// SEM a coluna `scope`) é aberto com o AppDatabase atual (v29) e o `onUpgrade`
// adiciona a coluna `scope` (default `commercial`) de forma idempotente e
// não-destrutiva, preservando os registros existentes.
//
// Validar que:
// 1. `user_version` avança para 29.
// 2. A coluna `scope` existe e linhas legadas têm default `commercial`.
// 3. Um bloco legado é lido via `AgendaBlockMapper.toDomain` como commercial.
// 4. `PRAGMA integrity_check` retorna ok.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/data/mappers/agenda_block_mapper.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens the raw connection without running migrations (to build the genuine
/// v28 database via SQL).
class _RawV28ExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 28;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v28 -> v29 (AgendaBlocks.scope)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_agenda_scope_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV28Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV28ExecutorUser());
      // Tabela v28 SEM a coluna `scope`.
      await native.runCustom('''
        CREATE TABLE agenda_blocks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          notes TEXT,
          start INTEGER NOT NULL,
          \"end\" INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      // Dados legados reais (2 blocos, um em cada faixa).
      await native.runCustom('''
        INSERT INTO agenda_blocks
          (id, title, notes, start, \"end\", created_at, updated_at)
        VALUES
          ('legacy-commercial', 'Leilão de Gado Zebu', NULL,
           1788300000000, 1788318000000, 1788230211503, 1788230211503),
          ('legacy-busca', 'Busca Isabella na Escola', 'pessoal',
           1788293400000, 1788293700000, 1788230211503, 1788230211503)
      ''');
      await native.runCustom('PRAGMA user_version = 28');
      await native.close();
    }

    test('upgrading a genuine v28 database adds scope default commercial and '
        'preserves legacy records', () async {
      await buildV28Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 36);

      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 36);

      // Coluna `scope` presente no schema.
      final cols = await upgraded
          .customSelect('PRAGMA table_info(agenda_blocks)')
          .get();
      final colNames = {for (final row in cols) row.read<String>('name')};
      expect(colNames, contains('scope'));

      // Linhas legadas passaram a ter default `commercial`.
      final rows = await upgraded.select(upgraded.agendaBlocks).get();
      expect(rows, hasLength(2));
      expect(
        rows.every((r) => r.scope == 'commercial'),
        isTrue,
        reason: 'registros legados devem herdar o default commercial',
      );

      // Mapper lê o bloco legado como commercial.
      final mapped = rows.map(AgendaBlockMapper.toDomain).toList();
      expect(
        mapped.every((b) => b.scope == AgendaOccupancyScope.commercial),
        isTrue,
      );

      // Um bloco comercial persistido volta como commercial; um novo
      // personal também redondo.
      final upgradedRepo = upgraded.agendaBlocksDao;
      await upgradedRepo.insertRow(
        AgendaBlockMapper.toInsertCompanion(
          AgendaBlock(
            id: 'new-personal',
            title: 'Recolher criança',
            start: DateTime(2026, 9, 2, 15),
            end: DateTime(2026, 9, 2, 16),
            createdAt: DateTime(2026, 9, 1),
            updatedAt: DateTime(2026, 9, 1),
            scope: AgendaOccupancyScope.personal,
          ),
        ),
      );
      final personal = await upgradedRepo.getById('new-personal');
      expect(personal!.scope, 'personal');

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });
  });
}
