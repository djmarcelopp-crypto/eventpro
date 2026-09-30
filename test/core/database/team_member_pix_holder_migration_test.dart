// PLAY EQUIPE & ESCALAS — ajuste final: testa a migração real v22 -> v24
// (colunas `pix_holder_name` e `account_holder_type` em `team_members`) contra
// um banco SQLite genuíno v22, construído via SQL com o schema físico da
// versão anterior (com `photo_reference`, `pix`, `bank`, `agency`, `account`,
// `account_type`, `professional_rating`, mas sem `pix_holder_name` nem
// `account_holder_type`).
//
// Fluxo: cria o banco v22 com dados (incluindo PIX, foto e avaliação) -> fecha
// -> reabre com o AppDatabase atual (v24) -> onUpgrade adiciona as colunas ->
// valida que os dados existentes foram preservados intactos (PIX/foto/
// avaliação intactos) e que titular/tipo de titular ficam null nos
// colaboradores antigos.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal [QueryExecutorUser] that just opens the raw connection without
/// running any migration (used to build the genuine v22 database via SQL).
class _RawExecutorUser implements QueryExecutorUser {
  @override
  int get schemaVersion => 22;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {}
}

void main() {
  group('schema migration v22 -> v23 (PIX holder name)', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'eventpro_pix_holder_migration_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'adds pix_holder_name and preserves existing team member data',
      () async {
        final native = NativeDatabase(dbFile);
        await native.ensureOpen(_RawExecutorUser());
        await native.runCustom('PRAGMA user_version = 22');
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
          bank TEXT,
          agency TEXT,
          account TEXT,
          account_type TEXT,
          professional_rating INTEGER,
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
          'photo_reference, pix, bank, agency, account, account_type, '
          'professional_rating, created_at, updated_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'member-1',
            'Carlos Demo',
            '67999990000',
            'carlos@example.com',
            'role-dj',
            'DJ principal',
            80_000,
            'active',
            'team/images/committed/carlos.jpg',
            '71817344153',
            'Banco X',
            '1234',
            '56789',
            'checking',
            5,
            1_700_000_000_000,
            1_700_000_000_000,
          ],
        );
        await native.runCustom(
          'INSERT INTO team_members '
          '(id, name, phone, email, role_id, observations, daily_rate, status, '
          'photo_reference, pix, bank, agency, account, account_type, '
          'professional_rating, created_at, updated_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            'member-2',
            'Ana Fotógrafa',
            '67999990001',
            null,
            'role-dj',
            null,
            50_000,
            'inactive',
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            1_700_000_000_000,
            1_700_000_000_000,
          ],
        );
        await native.close();

        final upgraded = AppDatabase.forTesting(dbFile);
        addTearDown(upgraded.close);

        expect(upgraded.schemaVersion, 35);

        final version = await upgraded
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), 35);

        final columns = await upgraded
            .customSelect('PRAGMA table_info(team_members)')
            .get();
        final columnNames = columns.map((row) => row.data['name']).toSet();
        expect(
          columnNames,
          containsAll(['pix_holder_name', 'account_holder_type']),
        );

        final rows = await upgraded.select(upgraded.teamMembers).get();
        expect(rows, hasLength(2));

        final first = rows.firstWhere((row) => row.id == 'member-1');
        expect(first.name, 'Carlos Demo');
        expect(first.photoReference, 'team/images/committed/carlos.jpg');
        expect(first.pix, '71817344153');
        expect(first.pixHolderName, isNull);
        expect(first.bank, 'Banco X');
        expect(first.agency, '1234');
        expect(first.account, '56789');
        expect(first.accountType, 'checking');
        expect(first.accountHolderType, isNull);
        expect(first.professionalRating, 5);

        final second = rows.firstWhere((row) => row.id == 'member-2');
        expect(second.name, 'Ana Fotógrafa');
        expect(second.photoReference, isNull);
        expect(second.pix, isNull);
        expect(second.pixHolderName, isNull);
        expect(second.accountHolderType, isNull);
        expect(second.professionalRating, isNull);

        final integrity = await upgraded
            .customSelect('PRAGMA integrity_check')
            .getSingle();
        expect(integrity.data.values.single, 'ok');
      },
    );
  });
}
