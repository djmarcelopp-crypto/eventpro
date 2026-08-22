import 'package:flutter_test/flutter_test.dart';

import '../operations_test_helpers.dart';

void main() {
  group('LotTeamMember', () {
    test('keeps the roster references as the source of truth', () {
      final member = buildLotTeamMember();

      expect(member.teamMemberId, 'tm-1');
      expect(member.roleId, 'role-1');
    });

    test('snapshots the operational fields at creation time', () {
      final member = buildLotTeamMember();

      expect(member.name, 'João Souza');
      expect(member.roleName, 'Técnico de Áudio');
      expect(member.dailyRate, 45000);
      expect(member.professionalRating, 5);
      expect(member.isResponsible, isFalse);
    });

    test('professionalRating is nullable', () {
      final member = buildLotTeamMember(professionalRating: null);
      expect(member.professionalRating, isNull);
    });

    test('copyWith preserves snapshot unless cleared', () {
      final member = buildLotTeamMember();

      final updated = member.copyWith(
        name: 'João Souza (atualizado)',
        dailyRate: 50000,
        isResponsible: true,
      );

      expect(updated.name, 'João Souza (atualizado)');
      expect(updated.dailyRate, 50000);
      expect(updated.isResponsible, isTrue);
      expect(updated.roleName, member.roleName);
      expect(updated.professionalRating, member.professionalRating);

      final cleared = updated.copyWith(clearProfessionalRating: true);
      expect(cleared.professionalRating, isNull);
    });
  });
}
