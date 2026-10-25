// AGENDA — NATUREZA DO COMPROMISSO (v36 -> v37).
//
// Testa a migração real: um banco SQLite genuíno v36 (`agenda_blocks` COM a
// coluna `scope` e SEM a coluna `kind`) é aberto com o AppDatabase atual (v37)
// e o `onUpgrade` adiciona `kind` (default `block`) de forma idempotente e
// não-destrutiva, preservando integralmente os registros existentes.
//
// Validar que:
// 1. `user_version` avança para 37.
// 2. A coluna `kind` existe e TODAS as linhas legadas ficam `block`.
// 3. Nenhum outro campo é alterado (título, datas, notas, escopo).
// 4. Um evento criado depois da migração é lido como evento.
// 5. `PRAGMA integrity_check` retorna ok.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/agenda/data/mappers/agenda_block_mapper.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens the raw connection without running migrations (to build the genuine
/// v36 database via SQL).
class _RawV36ExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 36;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v36 -> v37 (AgendaBlocks.kind)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_agenda_kind_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV36Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawV36ExecutorUser());
      // Tabela v36: COM `scope`, SEM `kind`.
      await native.runCustom('''
        CREATE TABLE agenda_blocks (
          id TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          notes TEXT,
          start INTEGER NOT NULL,
          "end" INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          scope TEXT NOT NULL DEFAULT 'commercial'
        )
      ''');
      // Os dois registros reais do PO + um bloqueio pessoal, todos v36.
      await native.runCustom('''
        INSERT INTO agenda_blocks
          (id, title, notes, start, "end", created_at, updated_at, scope)
        VALUES
          ('01a15f70-e037-74ab-bee7-3b97eaa19cea',
           'INAUGURACAO IGREJA MATRIZ', NULL,
           1793307600000, 1793322000000, 1792602595383, 1792602595383,
           'commercial'),
          ('01a15f6b-1c0f-74d1-bc48-0d76797beb48',
           'LEILAO DO AMOR - ZEBU LEILÕES', NULL,
           1793397600000, 1793415600000, 1792602217487, 1792602257558,
           'commercial'),
          ('legacy-personal', 'Buscar Isabella na escola', 'pessoal',
           1793296800000, 1793298600000, 1792599000000, 1792599000000,
           'personal')
      ''');
      await native.runCustom('PRAGMA user_version = 36');
      await native.close();
    }

    test('upgrading a genuine v36 database adds kind default block and keeps '
        'every existing field intact', () async {
      await buildV36Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 38);

      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 38);

      // Coluna `kind` presente no schema.
      final cols = await upgraded
          .customSelect('PRAGMA table_info(agenda_blocks)')
          .get();
      final colNames = {for (final row in cols) row.read<String>('name')};
      expect(colNames, contains('kind'));

      final rows = await upgraded.select(upgraded.agendaBlocks).get();
      expect(rows, hasLength(3));

      // Toda linha legada herda `block`: nada é promovido a evento.
      expect(
        rows.every((r) => r.kind == 'block'),
        isTrue,
        reason: 'registros legados devem herdar o default block',
      );

      final inauguration = rows.singleWhere(
        (r) => r.id == '01a15f70-e037-74ab-bee7-3b97eaa19cea',
      );
      expect(inauguration.title, 'INAUGURACAO IGREJA MATRIZ');
      expect(inauguration.start, 1793307600000);
      expect(inauguration.end, 1793322000000);
      expect(inauguration.createdAt, 1792602595383);
      expect(inauguration.scope, 'commercial');
      expect(inauguration.notes, isNull);

      final auction = rows.singleWhere(
        (r) => r.id == '01a15f6b-1c0f-74d1-bc48-0d76797beb48',
      );
      expect(auction.title, 'LEILAO DO AMOR - ZEBU LEILÕES');
      expect(auction.start, 1793397600000);
      expect(auction.end, 1793415600000);
      // A data de atualização original (edição de 40s) é preservada.
      expect(auction.updatedAt, 1792602257558);

      final mapped = rows.map(AgendaBlockMapper.toDomain).toList();
      expect(
        mapped.every((b) => b.kind == AgendaBlockKind.block),
        isTrue,
      );
      expect(
        mapped.map((b) => AgendaOccupancy.fromBlock(b).kind),
        everyElement(AgendaOccupancyKind.block),
      );

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });

    test('after the migration a record can be explicitly promoted to event '
        'and round-trips as event', () async {
      await buildV36Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      final dao = upgraded.agendaBlocksDao;
      final row = await dao.getById('01a15f70-e037-74ab-bee7-3b97eaa19cea');
      expect(row, isNotNull);

      await dao.updateRow(
        AgendaBlockMapper.toUpdateCompanion(
          AgendaBlockMapper.toDomain(row!).copyWith(kind: AgendaBlockKind.event),
        ),
      );

      final reread = await dao.getById('01a15f70-e037-74ab-bee7-3b97eaa19cea');
      expect(reread!.kind, 'event');
      // Data/hora/título intocados pela promoção de tipo.
      expect(reread.title, 'INAUGURACAO IGREJA MATRIZ');
      expect(reread.start, 1793307600000);
      expect(reread.end, 1793322000000);
      expect(reread.notes, isNull);

      final domain = AgendaBlockMapper.toDomain(reread);
      expect(domain.kind, AgendaBlockKind.event);
      expect(
        AgendaOccupancy.fromBlock(domain).kind,
        AgendaOccupancyKind.event,
      );

      // O bloqueio pessoal continua bloqueio.
      final personal = await dao.getById('legacy-personal');
      expect(personal!.kind, 'block');

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });
  });
}
