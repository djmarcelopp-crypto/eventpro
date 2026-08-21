import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:eventpro/features/team/utils/team_member_deletion_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_team_image_storage_service.dart';

void main() {
  TeamMember buildMember({String? photoReference = 'team/images/ana_1.jpg'}) {
    return TeamMember(
      id: 'm-1',
      name: 'Ana Silva',
      phone: '11999999999',
      roleId: 'role-1',
      dailyRate: 25_000,
      status: TeamMemberStatus.active,
      photoReference: photoReference,
      createdAt: DateTime(2026, 7, 1),
      updatedAt: DateTime(2026, 7, 1),
    );
  }

  group('TeamMemberDeletionCoordinator', () {
    test('deletes row and removes committed photo when present', () async {
      final storage = FakeTeamImageStorageService();
      final member = buildMember();

      await TeamMemberDeletionCoordinator.deletePermanentlyWith(
        member,
        deleteRow: (id) async {
          expect(id, member.id);
        },
        imageStorage: storage,
      );

      expect(storage.deletedReferences, ['team/images/ana_1.jpg']);
    });

    test('deletes row without touching storage when no photo', () async {
      final storage = FakeTeamImageStorageService();
      final member = buildMember(photoReference: null);

      await TeamMemberDeletionCoordinator.deletePermanentlyWith(
        member,
        deleteRow: (id) async {},
        imageStorage: storage,
      );

      expect(storage.deletedReferences, isEmpty);
    });

    test('does not throw when photo cleanup fails', () async {
      final storage = FakeTeamImageStorageService()..failDelete = true;
      final member = buildMember();

      await TeamMemberDeletionCoordinator.deletePermanentlyWith(
        member,
        deleteRow: (id) async {},
        imageStorage: storage,
      );
    });
  });
}
