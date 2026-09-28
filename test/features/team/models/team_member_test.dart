import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/models/team_member_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TeamMember', () {
    final createdAt = DateTime(2026, 7, 1, 10);
    final updatedAt = DateTime(2026, 7, 1, 10);

    TeamMember buildMember({
      String id = 'member-1',
      String name = 'Ana Silva',
      String phone = '67999990000',
      String? email = 'ana@example.com',
      String roleId = 'role-dj',
      String observations = 'Prefere turnos noturnos',
      int dailyRate = 35000,
      TeamMemberStatus status = TeamMemberStatus.active,
      String? photoReference,
      String? pix,
      String? pixHolderName,
      String? bank,
      String? agency,
      String? account,
      TeamMemberAccountType? accountType,
      TeamMemberAccountHolderType? accountHolderType,
      int? professionalRating,
    }) {
      return TeamMember(
        id: id,
        name: name,
        phone: phone,
        email: email,
        roleId: roleId,
        observations: observations,
        dailyRate: dailyRate,
        status: status,
        photoReference: photoReference,
        pix: pix,
        pixHolderName: pixHolderName,
        bank: bank,
        agency: agency,
        account: account,
        accountType: accountType,
        accountHolderType: accountHolderType,
        professionalRating: professionalRating,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
    }

    test('observations defaults to empty and email to null', () {
      final member = TeamMember(
        id: 'member-1',
        name: 'Ana Silva',
        phone: '67999990000',
        roleId: 'role-dj',
        dailyRate: 0,
        status: TeamMemberStatus.active,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      expect(member.observations, '');
      expect(member.email, isNull);
    });

    test('photo, payment and rating default to null', () {
      final member = TeamMember(
        id: 'member-1',
        name: 'Ana Silva',
        phone: '67999990000',
        roleId: 'role-dj',
        dailyRate: 0,
        status: TeamMemberStatus.active,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      expect(member.photoReference, isNull);
      expect(member.pix, isNull);
      expect(member.pixHolderName, isNull);
      expect(member.bank, isNull);
      expect(member.agency, isNull);
      expect(member.account, isNull);
      expect(member.accountType, isNull);
      expect(member.accountHolderType, isNull);
      expect(member.professionalRating, isNull);
      expect(member.hasPaymentData, isFalse);
    });

    test('hasPaymentData reflects any payment field', () {
      expect(buildMember().hasPaymentData, isFalse);
      expect(buildMember(pix: 'chave-pix').hasPaymentData, isTrue);
      expect(buildMember(pixHolderName: 'João Silva').hasPaymentData, isTrue);
      expect(buildMember(bank: 'Nubank').hasPaymentData, isTrue);
      expect(
        buildMember(accountType: TeamMemberAccountType.savings).hasPaymentData,
        isTrue,
      );
      expect(
        buildMember(
          accountHolderType: TeamMemberAccountHolderType.legal,
        ).hasPaymentData,
        isTrue,
      );
    });

    test('status helpers reflect status', () {
      expect(buildMember().isActive, isTrue);
      expect(
        buildMember(status: TeamMemberStatus.unavailable).isUnavailable,
        isTrue,
      );
      expect(buildMember(status: TeamMemberStatus.inactive).isInactive, isTrue);
    });

    test('equality compares all fields', () {
      final a = buildMember();
      final b = buildMember();
      final different = buildMember(name: 'Outro');
      final differentPhoto = buildMember(photoReference: 'team/images/x.jpg');
      final differentPix = buildMember(pix: 'chave');
      final differentHolder = buildMember(pixHolderName: 'João Silva');
      final differentAccountType = buildMember(
        accountHolderType: TeamMemberAccountHolderType.legal,
      );
      final differentRating = buildMember(professionalRating: 5);

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(different)));
      expect(a, isNot(equals(differentPhoto)));
      expect(a, isNot(equals(differentPix)));
      expect(a, isNot(equals(differentHolder)));
      expect(a, isNot(equals(differentAccountType)));
      expect(a, isNot(equals(differentRating)));
    });

    test('copyWith preserves original values when no override is given', () {
      final original = buildMember();
      final copy = original.copyWith();

      expect(copy, equals(original));
      expect(identical(copy, original), isFalse);
    });

    test('copyWith overrides selected fields and can clear email', () {
      final original = buildMember();
      final copy = original.copyWith(
        name: 'Bruno',
        dailyRate: 40000,
        status: TeamMemberStatus.unavailable,
        clearEmail: true,
      );

      expect(copy.id, original.id);
      expect(copy.name, 'Bruno');
      expect(copy.dailyRate, 40000);
      expect(copy.status, TeamMemberStatus.unavailable);
      expect(copy.email, isNull);
      expect(copy.phone, original.phone);
      expect(copy.roleId, original.roleId);
    });

    test('copyWith overrides photo, payment and rating fields', () {
      final original = buildMember();
      final copy = original.copyWith(
        photoReference: 'team/images/novo.jpg',
        pix: 'pix-novo',
        pixHolderName: 'João da Silva',
        bank: 'Banco X',
        agency: '1234',
        account: '56789',
        accountType: TeamMemberAccountType.checking,
        accountHolderType: TeamMemberAccountHolderType.individual,
        professionalRating: 4,
      );

      expect(copy.photoReference, 'team/images/novo.jpg');
      expect(copy.pix, 'pix-novo');
      expect(copy.pixHolderName, 'João da Silva');
      expect(copy.bank, 'Banco X');
      expect(copy.agency, '1234');
      expect(copy.account, '56789');
      expect(copy.accountType, TeamMemberAccountType.checking);
      expect(copy.accountHolderType, TeamMemberAccountHolderType.individual);
      expect(copy.professionalRating, 4);
    });

    test('copyWith can clear photo, payment data and rating', () {
      final original = buildMember(
        photoReference: 'team/images/x.jpg',
        pix: 'pix',
        pixHolderName: 'Titular',
        bank: 'Banco',
        agency: '1',
        account: '2',
        accountType: TeamMemberAccountType.savings,
        accountHolderType: TeamMemberAccountHolderType.legal,
        professionalRating: 3,
      );

      final copy = original.copyWith(
        clearPhotoReference: true,
        clearPaymentData: true,
        clearProfessionalRating: true,
      );

      expect(copy.photoReference, isNull);
      expect(copy.pix, isNull);
      expect(copy.pixHolderName, isNull);
      expect(copy.bank, isNull);
      expect(copy.agency, isNull);
      expect(copy.account, isNull);
      expect(copy.accountType, isNull);
      expect(copy.accountHolderType, isNull);
      expect(copy.professionalRating, isNull);
      expect(copy.hasPaymentData, isFalse);
    });
  });

  group('TeamMemberAccountType', () {
    test('labels follow the official scale', () {
      expect(TeamMemberAccountType.checking.label, 'Corrente');
      expect(TeamMemberAccountType.savings.label, 'Poupança');
    });

    test('fromNameOrNull parses valid names and null for empty/unknown', () {
      expect(
        TeamMemberAccountTypeLabels.fromNameOrNull('checking'),
        TeamMemberAccountType.checking,
      );
      expect(
        TeamMemberAccountTypeLabels.fromNameOrNull('savings'),
        TeamMemberAccountType.savings,
      );
      expect(TeamMemberAccountTypeLabels.fromNameOrNull(null), isNull);
      expect(TeamMemberAccountTypeLabels.fromNameOrNull(''), isNull);
      expect(TeamMemberAccountTypeLabels.fromNameOrNull('corrente'), isNull);
    });
  });

  group('TeamMemberAccountHolderType', () {
    test('labels distinguish physical and legal persons', () {
      expect(TeamMemberAccountHolderType.individual.label, 'Pessoa Física');
      expect(TeamMemberAccountHolderType.legal.label, 'Pessoa Jurídica');
    });

    test('fromNameOrNull parses valid names and null for empty/unknown', () {
      expect(
        TeamMemberAccountHolderTypeLabels.fromNameOrNull('individual'),
        TeamMemberAccountHolderType.individual,
      );
      expect(
        TeamMemberAccountHolderTypeLabels.fromNameOrNull('legal'),
        TeamMemberAccountHolderType.legal,
      );
      expect(TeamMemberAccountHolderTypeLabels.fromNameOrNull(null), isNull);
      expect(TeamMemberAccountHolderTypeLabels.fromNameOrNull(''), isNull);
      expect(
        TeamMemberAccountHolderTypeLabels.fromNameOrNull('física'),
        isNull,
      );
    });
  });
}
