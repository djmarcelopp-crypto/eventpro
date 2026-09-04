// PLAY ESTOQUE & EQUIPAMENTOS — testa a migração real v20 -> v21 (coluna
// `barcode` em `equipment`) contra um banco SQLite genuíno v20, construído via
// SQL com o schema físico da versão anterior (com `image_reference`, sem
// `barcode`).
//
// Fluxo: cria o banco v20 com dados -> fecha -> reabre com o AppDatabase atual
// (v21) -> onUpgrade adiciona `barcode` -> valida que os dados existentes
// (incluindo `image_reference`) foram preservados intactos.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal [QueryExecutorUser] that just opens the raw connection without
/// running any migration (used to build the genuine v20 database via SQL).
class _RawExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 20;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v20 -> v21 (Equipment barcode)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_equipment_barcode_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('adds barcode column and preserves existing equipment data', () async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawExecutorUser());
      await native.runCustom('PRAGMA user_version = 20');
      await native.runCustom('''
        CREATE TABLE equipment_categories (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          active INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE equipment (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT NOT NULL,
          category_id TEXT NOT NULL,
          serial_number TEXT,
          total_quantity INTEGER NOT NULL,
          image_reference TEXT,
          status TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom(
        'INSERT INTO equipment_categories '
        '(id, name, active, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?)',
        ['cat-sound', 'Som', 1, 1_700_000_000_000, 1_700_000_000_000],
      );
      await native.runCustom(
        'INSERT INTO equipment '
        '(id, name, description, category_id, serial_number, total_quantity, '
        'image_reference, status, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'eq-1',
          'Mesa de som',
          'Mesa digital 16 canais',
          'cat-sound',
          'SN-100',
          2,
          'equipment/images/eq-1_1.jpg',
          'available',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.runCustom(
        'INSERT INTO equipment '
        '(id, name, description, category_id, serial_number, total_quantity, '
        'image_reference, status, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'eq-2',
          'Microfone',
          'Sem foto nem barcode',
          'cat-sound',
          null,
          4,
          null,
          'maintenance',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.close();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 31);

      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 31);

      final columns = await upgraded
          .customSelect('PRAGMA table_info(equipment)')
          .get();
      final columnNames = columns.map((row) => row.data['name']).toSet();
      expect(columnNames, contains('barcode'));
      expect(columnNames, contains('image_reference'));

      final rows = await upgraded.select(upgraded.equipments).get();
      expect(rows, hasLength(2));

      final first = rows.firstWhere((row) => row.id == 'eq-1');
      expect(first.name, 'Mesa de som');
      expect(first.serialNumber, 'SN-100');
      expect(first.imageReference, 'equipment/images/eq-1_1.jpg');
      expect(first.barcode, isNull);
      expect(first.totalQuantity, 2);

      final second = rows.firstWhere((row) => row.id == 'eq-2');
      expect(second.barcode, isNull);
      expect(second.imageReference, isNull);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });
  });
}
