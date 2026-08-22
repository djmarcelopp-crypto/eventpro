import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/operations/data/repositories/drift_lot_team_member_repository.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../operations_database_helpers.dart';

void main() {
  group('DriftLotTeamMemberRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftLotTeamMemberRepository repository;

    final stamp = DateTime.utc(2026, 7, 1, 9);

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'lot_team_repo_test_',
      );
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftLotTeamMemberRepository(database);
      await seedOperationalParents(database);
      await seedOperationalLot(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists the operational snapshot fields', () async {
      final member = LotTeamMember(
        id: 'ltm-1',
        lotId: 'lot-1',
        teamMemberId: 'member-1',
        roleId: 'role-1',
        name: 'João Souza',
        roleName: 'Técnico de Áudio',
        dailyRate: 45_000,
        professionalRating: 5,
        isResponsible: true,
        createdAt: stamp,
      );

      await repository.insert(member);

      final persisted = await repository.findById('ltm-1');
      expect(persisted, isNotNull);
      expect(persisted!.teamMemberId, 'member-1');
      expect(persisted.roleId, 'role-1');
      expect(persisted.name, 'João Souza');
      expect(persisted.roleName, 'Técnico de Áudio');
      expect(persisted.dailyRate, 45_000);
      expect(persisted.professionalRating, 5);
      expect(persisted.isResponsible, isTrue);
    });

    test('professionalRating is nullable', () async {
      await repository.insert(
        LotTeamMember(
          id: 'ltm-2',
          lotId: 'lot-1',
          teamMemberId: 'member-2',
          roleId: 'role-2',
          name: 'Ana Lima',
          roleName: 'Motorista',
          dailyRate: 30_000,
          createdAt: stamp,
        ),
      );

      final persisted = await repository.findById('ltm-2');
      expect(persisted?.professionalRating, isNull);
      expect(persisted?.isResponsible, isFalse);
    });

    test('FK cascade deletes members when the lot is deleted', () async {
      await repository.insert(
        LotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          teamMemberId: 'member-1',
          roleId: 'role-1',
          name: 'João Souza',
          roleName: 'Técnico',
          dailyRate: 45_000,
          createdAt: stamp,
        ),
      );

      await (database.delete(database.operationalLots)
            ..where((row) => row.id.equals('lot-1')))
          .go();

      expect(await repository.listByLotId('lot-1'), isEmpty);
    });

    test('FK restrict blocks deleting a still-linked team member', () async {
      await repository.insert(
        LotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          teamMemberId: 'member-1',
          roleId: 'role-1',
          name: 'João Souza',
          roleName: 'Técnico',
          dailyRate: 45_000,
          createdAt: stamp,
        ),
      );

      await expectLater(
        (database.delete(database.teamMembers)
              ..where((row) => row.id.equals('member-1')))
            .go(),
        throwsA(anything),
      );
    });

    test('FK restrict blocks deleting a still-linked role', () async {
      await repository.insert(
        LotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          teamMemberId: 'member-1',
          roleId: 'role-1',
          name: 'João Souza',
          roleName: 'Técnico',
          dailyRate: 45_000,
          createdAt: stamp,
        ),
      );

      await expectLater(
        (database.delete(database.teamRoles)
              ..where((row) => row.id.equals('role-1')))
            .go(),
        throwsA(anything),
      );
    });
  });
}
