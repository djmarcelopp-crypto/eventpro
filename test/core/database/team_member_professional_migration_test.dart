// PLAY EQUIPE & ESCALAS — testa a migração real v21 -> v24 (colunas
// `photo_reference`, `pix`, `pix_holder_name`, `bank`, `agency`, `account`,
// `account_type`, `account_holder_type` e `professional_rating` em
// `team_members`) contra um banco SQLite genuíno v21, construído via SQL com o
// schema físico da versão anterior (sem as colunas novas).
//
// Fluxo: cria o banco v21 com dados -> fecha -> reabre com o AppDatabase atual
// (v24) -> onUpgrade adiciona as colunas -> valida que os dados existentes
// foram preservados intactos e que colaboradores sem dados novos continuam com
// campos null (avatar de iniciais / "Não avaliado" / "Não informado").
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal [QueryExecutorUser] that just opens the raw connection without
/// running any migration (used to build the genuine v21 database via SQL).
class _RawExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 21;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v21 -> v24 (TeamMember professional sheet)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_team_member_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('adds columns and preserves existing team member data', () async {
      final native = NativeDatabase(dbFile);
      await native.ensureOpen(_RawExecutorUser());
      await native.runCustom('PRAGMA user_version = 21');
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
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await native.runCustom(
        'INSERT INTO team_roles (id, name, description, active, created_at, updated_at) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [
          'role-dj',
          'DJ',
          'Disc jockey',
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
          'Carlos Demo',
          '67999990000',
          'carlos@example.com',
          'role-dj',
          'DJ principal',
          80_000,
          'active',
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
          'member-2',
          'Ana Fotógrafa',
          '67999990001',
          null,
          'role-dj',
          null,
          50_000,
          'inactive',
          1_700_000_000_000,
          1_700_000_000_000,
        ],
      );
      await native.close();

      final upgraded = AppDatabase.forTesting(dbFile);
      addTearDown(upgraded.close);

      expect(upgraded.schemaVersion, 34);

      final version = await upgraded
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 34);

      final columns = await upgraded
          .customSelect('PRAGMA table_info(team_members)')
          .get();
      final columnNames = columns.map((row) => row.data['name']).toSet();
      expect(
        columnNames,
        containsAll([
          'photo_reference',
          'pix',
          'pix_holder_name',
          'bank',
          'agency',
          'account',
          'account_type',
          'account_holder_type',
          'professional_rating',
        ]),
      );

      final rows = await upgraded.select(upgraded.teamMembers).get();
      expect(rows, hasLength(2));

      final first = rows.firstWhere((row) => row.id == 'member-1');
      expect(first.name, 'Carlos Demo');
      expect(first.email, 'carlos@example.com');
      expect(first.dailyRate, 80_000);
      expect(first.status, 'active');
      expect(first.photoReference, isNull);
      expect(first.pix, isNull);
      expect(first.pixHolderName, isNull);
      expect(first.bank, isNull);
      expect(first.agency, isNull);
      expect(first.account, isNull);
      expect(first.accountType, isNull);
      expect(first.accountHolderType, isNull);
      expect(first.professionalRating, isNull);

      final second = rows.firstWhere((row) => row.id == 'member-2');
      expect(second.name, 'Ana Fotógrafa');
      expect(second.email, isNull);
      expect(second.professionalRating, isNull);

      final integrity = await upgraded
          .customSelect('PRAGMA integrity_check')
          .getSingle();
      expect(integrity.data.values.single, 'ok');
    });
  });
}
