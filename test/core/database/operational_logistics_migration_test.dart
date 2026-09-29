// LOGÍSTICA + CHECKPOINT (FASE 3F) — testa a migração real v26 -> v27 contra
// um banco SQLite genuíno v26 (schema completo da FASE 3E), construído via
// SQL com as tabelas base + as 6 tabelas do lote operacional, mas SEM
// `lot_checkpoints` e `lot_status_history`.
//
// Fluxo: cria o banco v26 com dados reais (quote, equipment, team, vehicle,
// lote) -> fecha -> reabre com o AppDatabase atual (v27) -> onUpgrade cria as
// 2 tabelas novas -> valida que os dados anteriores foram preservados intactos
// e que o novo schema está íntegro.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal [QueryExecutorUser] that just opens the raw connection without
/// running any migration (used to build the genuine v26 database via SQL).
class _RawExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 26;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v26 -> v27 (logística + checkpoint)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_logistics_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> createBaseTables(NativeDatabase native) async {
      // Quotes (v4+).
      await native.runCustom('''
        CREATE TABLE quotes (
          id TEXT NOT NULL PRIMARY KEY,
          number TEXT NOT NULL,
          status TEXT NOT NULL,
          subtotal_cents INTEGER NOT NULL,
          discount_cents INTEGER NOT NULL,
          freight_cents INTEGER NOT NULL,
          total_cents INTEGER NOT NULL,
          valid_until TEXT,
          notes TEXT,
          internal_notes TEXT,
          revision INTEGER NOT NULL DEFAULT 1,
          responsible_name TEXT,
          payment_terms TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          approved_at INTEGER
        )
      ''');
      // Equipment (v5+).
      await native.runCustom('''
        CREATE TABLE equipment_categories (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT,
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
          category_id TEXT NOT NULL REFERENCES equipment_categories(id),
          serial_number TEXT,
          barcode TEXT,
          total_quantity INTEGER NOT NULL,
          image_reference TEXT,
          status TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      // Team (v7+).
      await native.runCustom('''
        CREATE TABLE team_roles (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT,
          active INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE team_members (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          phone TEXT NOT NULL,
          email TEXT,
          role_id TEXT NOT NULL REFERENCES team_roles(id),
          observations TEXT,
          daily_rate INTEGER NOT NULL,
          status TEXT NOT NULL,
          photo_reference TEXT,
          pix TEXT,
          pix_holder_name TEXT,
          bank TEXT,
          agency TEXT,
          account TEXT,
          account_type TEXT,
          account_holder_type TEXT,
          professional_rating INTEGER,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      // Vehicles (v9+).
      await native.runCustom('''
        CREATE TABLE vehicle_types (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT,
          active INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE vehicles (
          id TEXT NOT NULL PRIMARY KEY,
          plate TEXT NOT NULL,
          description TEXT NOT NULL,
          vehicle_type_id TEXT NOT NULL REFERENCES vehicle_types(id),
          payload_capacity_kg REAL NOT NULL,
          volume_capacity_m3 REAL NOT NULL,
          observations TEXT,
          status TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
    }

    Future<void> createOperationalTables(NativeDatabase native) async {
      await native.runCustom('''
        CREATE TABLE operational_lots (
          id TEXT NOT NULL PRIMARY KEY,
          quote_id TEXT NOT NULL REFERENCES quotes(id),
          number TEXT NOT NULL,
          status TEXT NOT NULL,
          event_name TEXT,
          client_name TEXT,
          event_date INTEGER,
          venue_name TEXT,
          responsible_team_member_id TEXT REFERENCES team_members(id),
          notes TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          finalized_at INTEGER,
          cancelled_at INTEGER
        )
      ''');
      await native.runCustom('''
        CREATE TABLE lot_equipment_items (
          id TEXT NOT NULL PRIMARY KEY,
          lot_id TEXT NOT NULL REFERENCES operational_lots(id),
          equipment_id TEXT NOT NULL REFERENCES equipment(id),
          equipment_name TEXT NOT NULL,
          planned_quantity INTEGER NOT NULL,
          separated_quantity INTEGER NOT NULL DEFAULT 0,
          checked_quantity INTEGER NOT NULL DEFAULT 0,
          departure_quantity INTEGER NOT NULL DEFAULT 0,
          return_quantity INTEGER NOT NULL DEFAULT 0,
          observation TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE lot_team_members (
          id TEXT NOT NULL PRIMARY KEY,
          lot_id TEXT NOT NULL REFERENCES operational_lots(id),
          team_member_id TEXT NOT NULL REFERENCES team_members(id),
          role_id TEXT NOT NULL REFERENCES team_roles(id),
          name TEXT NOT NULL,
          role_name TEXT NOT NULL,
          daily_rate INTEGER NOT NULL,
          professional_rating INTEGER,
          is_responsible INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE lot_vehicles (
          id TEXT NOT NULL PRIMARY KEY,
          lot_id TEXT NOT NULL REFERENCES operational_lots(id),
          vehicle_id TEXT NOT NULL REFERENCES vehicles(id),
          plate TEXT NOT NULL,
          driver_team_member_id TEXT REFERENCES team_members(id),
          planned_departure_at INTEGER,
          planned_return_at INTEGER,
          notes TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE lot_checklist_items (
          id TEXT NOT NULL PRIMARY KEY,
          lot_id TEXT NOT NULL REFERENCES operational_lots(id),
          title TEXT NOT NULL,
          category TEXT NOT NULL,
          sort_order INTEGER NOT NULL,
          is_done INTEGER NOT NULL DEFAULT 0,
          completed_at INTEGER,
          created_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom('''
        CREATE TABLE lot_movements (
          id TEXT NOT NULL PRIMARY KEY,
          lot_id TEXT NOT NULL REFERENCES operational_lots(id),
          lot_vehicle_id TEXT REFERENCES lot_vehicles(id),
          kind TEXT NOT NULL,
          occurred_at INTEGER NOT NULL,
          responsible_team_member_id TEXT REFERENCES team_members(id),
          notes TEXT,
          created_at INTEGER NOT NULL
        )
      ''');
    }

    Future<void> seedBaseData(NativeDatabase native) async {
      await native.runCustom(
        'INSERT INTO quotes '
        '(id, number, status, subtotal_cents, discount_cents, freight_cents, '
        'total_cents, revision, created_at, updated_at, approved_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'quote-1',
          'ORC-2026-0001',
          'approved',
          100_000,
          0,
          0,
          100_000,
          1,
          1_700_000_000_000,
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.runCustom(
        'INSERT INTO equipment_categories '
        '(id, name, description, active, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          'eq-cat-1',
          'Som',
          'Caixas e mesas',
          1,
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.runCustom(
        'INSERT INTO equipment '
        '(id, name, description, category_id, total_quantity, status, '
        'created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'eq-1',
          'Caixa de Som',
          'JBL EON',
          'eq-cat-1',
          10,
          'available',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.runCustom(
        'INSERT INTO team_roles '
        '(id, name, description, active, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          'role-1',
          'Técnico de Áudio',
          null,
          1,
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.runCustom(
        'INSERT INTO team_members '
        '(id, name, phone, email, role_id, observations, daily_rate, status, '
        'created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'member-1',
          'João Souza',
          '67999990000',
          null,
          'role-1',
          null,
          45_000,
          'active',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.runCustom(
        'INSERT INTO vehicle_types '
        '(id, name, description, active, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        ['veh-type-1', 'Van', null, 1, 1_700_000_000_000, 1_700_000_000_000],
      );
      await native.runCustom(
        'INSERT INTO vehicles '
        '(id, plate, description, vehicle_type_id, payload_capacity_kg, '
        'volume_capacity_m3, observations, status, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'veh-1',
          'ABC1D23',
          'Van 12 lugares',
          'veh-type-1',
          900.0,
          4.0,
          null,
          'available',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
    }

    Future<void> buildV26Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawExecutorUser());
      await native.runCustom('PRAGMA user_version = 26');
      await createBaseTables(native);
      await createOperationalTables(native);
      await seedBaseData(native);
      await native.runCustom(
        'INSERT INTO operational_lots '
        '(id, quote_id, number, status, event_name, client_name, '
        'created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'lot-1',
          'quote-1',
          'LOT-2026-0001',
          'planned',
          'Casamento Ana & João',
          'Maria Silva',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.close();
    }

    Future<void> buildV24Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawExecutorUser());
      await native.runCustom('PRAGMA user_version = 24');
      await createBaseTables(native);
      await seedBaseData(native);
      await native.close();
    }

    test('upgrading a genuine v26 database creates lot_checkpoints and '
        'lot_status_history and preserves existing data', () async {
      await buildV26Database();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 34);

      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 34);

      // Dados existentes preservados intactos.
      final quotes = await upgraded.select(upgraded.quotes).get();
      expect(quotes.single.id, 'quote-1');
      expect(quotes.single.number, 'ORC-2026-0001');

      final equipment = await upgraded.select(upgraded.equipments).get();
      expect(equipment.single.totalQuantity, 10);

      final members = await upgraded.select(upgraded.teamMembers).get();
      expect(members.single.name, 'João Souza');

      final vehicles = await upgraded.select(upgraded.vehicles).get();
      expect(vehicles.single.plate, 'ABC1D23');

      final lots = await upgraded.select(upgraded.operationalLots).get();
      expect(lots.single.number, 'LOT-2026-0001');
      expect(lots.single.status, 'planned');

      // As 2 tabelas novas existem e estão vazias.
      final tables = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name IN ('lot_checkpoints', 'lot_status_history')",
          )
          .get();
      expect(
        tables.map((row) => row.data['name']).toSet(),
        containsAll(['lot_checkpoints', 'lot_status_history']),
      );

      expect(await upgraded.select(upgraded.lotCheckpoints).get(), isEmpty);
      expect(await upgraded.select(upgraded.lotStatusHistory).get(), isEmpty);

      // Os 3 índices anotados da FASE 3F são criados pela migração.
      final indexNames = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND (name LIKE 'idx_lot_checkpoints_%' "
            "OR name LIKE 'idx_lot_status_history_%')",
          )
          .get();
      final names = indexNames.map((row) => row.data['name']).toSet();
      expect(
        names,
        containsAll([
          'idx_lot_checkpoints_lot_occurred',
          'idx_lot_checkpoints_lot_type',
          'idx_lot_status_history_lot_changed',
        ]),
      );

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });

    test(
      'jumping from v24 to v27 creates the 3E tables and the 3F tables too',
      () async {
        await buildV24Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 34);

        final tables = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name IN ('operational_lots', 'lot_equipment_items', "
              "'lot_team_members', 'lot_vehicles', 'lot_checklist_items', "
              "'lot_movements', 'lot_checkpoints', 'lot_status_history')",
            )
            .get();
        expect(tables, hasLength(8));

        // Índices 3E + 3F presentes no salto.
        final indexes = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' "
              "AND (name LIKE 'idx_operational_lots_%' "
              "OR name LIKE 'idx_lot_%')",
            )
            .get();
        expect(indexes.length, 18);

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');
      },
    );
  });
}
