// LOTE OPERACIONAL (FASE 3B) — testa a migração real v24 -> v25 contra um
// banco SQLite genuíno v24, construído via SQL com o schema físico da versão
// anterior (com todas as tabelas existentes até a FASE 3A, mas SEM as 6
// tabelas do domínio operacional).
//
// Fluxo: cria o banco v24 com dados reais (quote, equipment, team, vehicle)
// -> fecha -> reabre com o AppDatabase atual (v25) -> onUpgrade cria as 6
// tabelas do lote operacional -> valida que os dados anteriores foram
// preservados intactos e que o novo schema está íntegro.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'legacy_schema/legacy_app_database_v1.dart';

/// Minimal [QueryExecutorUser] that just opens the raw connection without
/// running any migration (used to build the genuine v24 database via SQL).
class _RawExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 24;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v24 -> v25 (lote operacional)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_operational_lot_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> buildV24Database() async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawExecutorUser());
      await native.runCustom('PRAGMA user_version = 24');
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
      // Dados existentes na v24.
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
        'photo_reference, pix, pix_holder_name, bank, agency, account, '
        'account_type, account_holder_type, professional_rating, '
        'created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          'member-1',
          'João Souza',
          '67999990000',
          null,
          'role-1',
          null,
          45_000,
          'active',
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          5,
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
      await native.close();
    }

    test(
      'upgrading a genuine v24 database creates the 6 operational tables and preserves existing data',
      () async {
        await buildV24Database();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 31);

        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 31);

        // Dados existentes preservados intactos.
        final quotes = await upgraded.select(upgraded.quotes).get();
        expect(quotes.single.id, 'quote-1');
        expect(quotes.single.number, 'ORC-2026-0001');
        expect(quotes.single.status, 'approved');

        final equipment = await upgraded.select(upgraded.equipments).get();
        expect(equipment.single.id, 'eq-1');
        expect(equipment.single.totalQuantity, 10);

        final members = await upgraded.select(upgraded.teamMembers).get();
        expect(members.single.id, 'member-1');
        expect(members.single.name, 'João Souza');
        expect(members.single.professionalRating, 5);

        final vehicles = await upgraded.select(upgraded.vehicles).get();
        expect(vehicles.single.id, 'veh-1');
        expect(vehicles.single.plate, 'ABC1D23');

        // As 6 tabelas novas existem e estão vazias.
        final tables = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name IN ('operational_lots', 'lot_equipment_items', "
              "'lot_team_members', 'lot_vehicles', 'lot_checklist_items', "
              "'lot_movements')",
            )
            .get();
        final tableNames = tables.map((row) => row.data['name']).toSet();
        expect(
          tableNames,
          containsAll([
            'operational_lots',
            'lot_equipment_items',
            'lot_team_members',
            'lot_vehicles',
            'lot_checklist_items',
            'lot_movements',
          ]),
        );

        expect(await upgraded.select(upgraded.operationalLots).get(), isEmpty);
        expect(
          await upgraded.select(upgraded.lotEquipmentItems).get(),
          isEmpty,
        );
        expect(await upgraded.select(upgraded.lotTeamMembers).get(), isEmpty);
        expect(await upgraded.select(upgraded.lotVehicles).get(), isEmpty);
        expect(
          await upgraded.select(upgraded.lotChecklistItems).get(),
          isEmpty,
        );
        expect(await upgraded.select(upgraded.lotMovements).get(), isEmpty);

        // UNIQUE em operational_lots.number (criado pela migração).
        final numberIndex = await upgraded
            .customSelect(
              "SELECT sql FROM sqlite_master WHERE type = 'index' "
              "AND name = 'idx_operational_lots_number'",
            )
            .getSingle();
        expect(numberIndex.data['sql'], contains('UNIQUE'));

        // Todos os 15 índices anotados do domínio operacional são criados
        // pela migração (`createTable` não cria índices — eles são criados
        // explicitamente no onUpgrade).
        final indexNames = await upgraded
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'index' "
              "AND (name LIKE 'idx_operational_lots_%' "
              "OR name LIKE 'idx_lot_%')",
            )
            .get();
        final names = indexNames.map((row) => row.data['name']).toSet();
        expect(
          names,
          containsAll([
            'idx_operational_lots_quote_id',
            'idx_operational_lots_number',
            'idx_operational_lots_status',
            'idx_operational_lots_created_at',
            'idx_lot_equipment_items_lot_id',
            'idx_lot_equipment_items_equipment_id',
            'idx_lot_team_members_lot_id',
            'idx_lot_team_members_team_member_id',
            'idx_lot_team_members_role_id',
            'idx_lot_vehicles_lot_id',
            'idx_lot_vehicles_vehicle_id',
            'idx_lot_vehicles_driver_id',
            'idx_lot_checklist_items_lot_order',
            'idx_lot_movements_lot_occurred',
            'idx_lot_movements_vehicle_id',
          ]),
        );

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');
      },
    );

    test('jumping from v1 to v25 creates the operational tables too', () async {
      // Banco v1 GENUÍNO (fotografia congelada da TASK-024) — não uma
      // simulação manual de SQL. Garante que o salto v1 -> v25 passa por
      // todos os blocos de migração intermediários e ainda cria as 6
      // tabelas do lote operacional.
      final legacy = LegacyAppDatabaseV1.forTesting(dbFile);
      await legacy.batch((batch) {
        batch.insert(
          legacy.legacyClients,
          LegacyClientsCompanion.insert(
            id: 'client-v1',
            createdAt: 1_700_000_000_000,
            type: 'individual',
            name: 'Cliente v1',
          ),
        );
        batch.insert(
          legacy.legacyQuotes,
          LegacyQuotesCompanion.insert(
            id: 'quote-v1',
            number: 'ORC-2026-0001',
            status: 'approved',
            subtotalCents: 100_000,
            discountCents: 0,
            freightCents: 0,
            totalCents: 100_000,
            createdAt: 1_700_000_000_000,
            updatedAt: 1_700_000_000_000,
          ),
        );
      });
      expect(legacy.schemaVersion, 1);
      await legacy.close();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 31);

      final clients = await upgraded.select(upgraded.clients).get();
      expect(clients.single.id, 'client-v1');

      final quotes = await upgraded.select(upgraded.quotes).get();
      expect(quotes.single.id, 'quote-v1');
      expect(quotes.single.revision, 1);

      final tables = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name IN ('operational_lots', 'lot_equipment_items', "
            "'lot_team_members', 'lot_vehicles', 'lot_checklist_items', "
            "'lot_movements')",
          )
          .get();
      expect(tables, hasLength(6));

      // Índices do lote operacional também presentes no salto v1 -> v25.
      // A v27 adiciona idx_lot_checkpoints_* (2) e idx_lot_status_history_* (1),
      // totalizando 18 índices com os prefixos idx_operational_lots_/idx_lot_.
      final indexes = await upgraded
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name LIKE 'idx_operational_lots_%' "
            "OR name LIKE 'idx_lot_%'",
          )
          .get();
      expect(indexes.length, 18);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });
  });
}
