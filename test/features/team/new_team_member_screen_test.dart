import 'package:eventpro/features/team/models/team_member.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_team_member_repository.dart';
import 'team_test_helpers.dart';

void main() {
  testWidgets('creates member with payment and professional rating', (
    tester,
  ) async {
    final repository = FakeTeamMemberRepository();
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/new',
    );

    await tester.enterText(
      find.byKey(const Key('team_form_name')),
      'Carlos Demo',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_phone')),
      '67999990000',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_daily_rate')),
      '800,00',
    );

    await tester.tap(find.byKey(const Key('team_form_role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DJ').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('team_form_pix')),
      'carlos@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_pix_holder')),
      'Carlos Demo',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_bank')),
      'Nubank',
    );

    await tester.ensureVisible(
      find.byKey(const Key('team_form_account_type')),
    );
    await tester.tap(find.byKey(const Key('team_form_account_type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Corrente').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('team_form_account_holder_type')),
    );
    await tester.tap(find.byKey(const Key('team_form_account_holder_type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pessoa Física').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('team_rating_star_3')));
    await tester.tap(find.byKey(const Key('team_rating_star_3')));
    await tester.pumpAndSettle();

    expect(find.text('INTERMEDIÁRIO'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('team_form_save')));
    await tester.tap(find.byKey(const Key('team_form_save')));
    await tester.pumpAndSettle();

    final saved = await repository.listAll();
    expect(saved, hasLength(1));
    final member = saved.single;
    expect(member.name, 'Carlos Demo');
    expect(member.pix, 'carlos@example.com');
    expect(member.pixHolderName, 'Carlos Demo');
    expect(member.bank, 'Nubank');
    expect(member.accountType, TeamMemberAccountType.checking);
    expect(
      member.accountHolderType,
      TeamMemberAccountHolderType.individual,
    );
    expect(member.professionalRating, 3);
    expect(member.photoReference, isNull);
  });

  testWidgets('edits member payment and rating', (tester) async {
    final repository = FakeTeamMemberRepository(
      initialMembers: [
        buildTestMember(
          id: 'm-1',
          name: 'Ana Silva',
          pix: '71817344153',
          pixHolderName: 'Ana Silva',
        ),
      ],
    );
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/m-1/edit',
    );

    expect(find.text('EDITAR COLABORADOR'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('team_form_pix')),
      'ana@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_pix_holder')),
      'João da Silva',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_agency')),
      '1234-5',
    );

    await tester.ensureVisible(
      find.byKey(const Key('team_form_account_holder_type')),
    );
    await tester.tap(find.byKey(const Key('team_form_account_holder_type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pessoa Jurídica').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('team_rating_star_5')));
    await tester.tap(find.byKey(const Key('team_rating_star_5')));
    await tester.pumpAndSettle();

    expect(find.text('TOP'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('team_form_save')));
    await tester.tap(find.byKey(const Key('team_form_save')));
    await tester.pumpAndSettle();

    final updated = await repository.findById('m-1');
    expect(updated?.pix, 'ana@example.com');
    expect(updated?.pixHolderName, 'João da Silva');
    expect(updated?.agency, '1234-5');
    expect(
      updated?.accountHolderType,
      TeamMemberAccountHolderType.legal,
    );
    expect(updated?.professionalRating, 5);
    expect(updated?.name, 'Ana Silva');
  });

  testWidgets('edits holder type while preserving existing account type', (
    tester,
  ) async {
    final repository = FakeTeamMemberRepository(
      initialMembers: [
        buildTestMember(
          id: 'm-1',
          name: 'Carlos Demo',
          accountType: TeamMemberAccountType.checking,
          accountHolderType: TeamMemberAccountHolderType.individual,
          pix: '71817344153',
        ),
      ],
    );
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/m-1/edit',
    );

    await tester.ensureVisible(
      find.byKey(const Key('team_form_account_holder_type')),
    );
    await tester.tap(find.byKey(const Key('team_form_account_holder_type')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pessoa Jurídica').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('team_form_save')));
    await tester.tap(find.byKey(const Key('team_form_save')));
    await tester.pumpAndSettle();

    final updated = await repository.findById('m-1');
    expect(updated?.accountType, TeamMemberAccountType.checking);
    expect(
      updated?.accountHolderType,
      TeamMemberAccountHolderType.legal,
    );
    expect(updated?.pix, '71817344153');
  });

  testWidgets('saves holder type independent of account type combinations', (
    tester,
  ) async {
    final cases = [
      (TeamMemberAccountType.checking, TeamMemberAccountHolderType.individual),
      (TeamMemberAccountType.savings, TeamMemberAccountHolderType.individual),
      (TeamMemberAccountType.checking, TeamMemberAccountHolderType.legal),
      (TeamMemberAccountType.savings, TeamMemberAccountHolderType.legal),
    ];

    for (final (accountType, holderType) in cases) {
      final repository = FakeTeamMemberRepository();
      await pumpTeamApp(
        tester,
        memberRepository: repository,
        initialLocation: '/team/new',
      );

      await tester.enterText(
        find.byKey(const Key('team_form_name')),
        'Pessoa Teste',
      );
      await tester.enterText(
        find.byKey(const Key('team_form_phone')),
        '67999990000',
      );
      await tester.enterText(
        find.byKey(const Key('team_form_daily_rate')),
        '100,00',
      );

      await tester.tap(find.byKey(const Key('team_form_role')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DJ').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('team_form_account_type')),
      );
      await tester.tap(find.byKey(const Key('team_form_account_type')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(accountType.label).last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('team_form_account_holder_type')),
      );
      await tester.tap(
        find.byKey(const Key('team_form_account_holder_type')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(holderType.label).last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('team_form_save')));
      await tester.tap(find.byKey(const Key('team_form_save')));
      await tester.pumpAndSettle();

      final saved = await repository.listAll();
      final member = saved.single;
      expect(member.accountType, accountType);
      expect(member.accountHolderType, holderType);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    }
  });

  testWidgets('edits PIX holder while preserving existing PIX', (tester) async {
    final repository = FakeTeamMemberRepository(
      initialMembers: [
        buildTestMember(
          id: 'm-1',
          name: 'Carlos Demo',
          pix: '71817344153',
          photoReference: 'team/images/committed/carlos.jpg',
          professionalRating: 4,
        ),
      ],
    );
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/m-1/edit',
    );

    await tester.enterText(
      find.byKey(const Key('team_form_pix_holder')),
      'Carlos da Silva',
    );

    await tester.ensureVisible(find.byKey(const Key('team_form_save')));
    await tester.tap(find.byKey(const Key('team_form_save')));
    await tester.pumpAndSettle();

    final updated = await repository.findById('m-1');
    expect(updated?.pix, '71817344153');
    expect(updated?.pixHolderName, 'Carlos da Silva');
    expect(updated?.photoReference, 'team/images/committed/carlos.jpg');
    expect(updated?.professionalRating, 4);
  });

  testWidgets('rating can be removed back to not evaluated', (tester) async {
    final repository = FakeTeamMemberRepository(
      initialMembers: [
        buildTestMember(id: 'm-1', name: 'Ana Silva', professionalRating: 4),
      ],
    );
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/m-1/edit',
    );

    await tester.ensureVisible(find.byKey(const Key('team_rating_remove')));
    await tester.tap(find.byKey(const Key('team_rating_remove')));
    await tester.pumpAndSettle();

    expect(find.text('Não avaliado'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('team_form_save')));
    await tester.tap(find.byKey(const Key('team_form_save')));
    await tester.pumpAndSettle();

    final updated = await repository.findById('m-1');
    expect(updated?.professionalRating, isNull);
  });

  testWidgets('leaves payment empty fields as null', (tester) async {
    final repository = FakeTeamMemberRepository();
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/new',
    );

    await tester.enterText(
      find.byKey(const Key('team_form_name')),
      'Bruno Costa',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_phone')),
      '67999990001',
    );
    await tester.enterText(
      find.byKey(const Key('team_form_daily_rate')),
      '300,00',
    );

    await tester.tap(find.byKey(const Key('team_form_role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DJ').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('team_form_save')));
    await tester.tap(find.byKey(const Key('team_form_save')));
    await tester.pumpAndSettle();

    final saved = await repository.listAll();
    final member = saved.single;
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

  testWidgets('photo section renders before the professional rating', (
    tester,
  ) async {
    final repository = FakeTeamMemberRepository();
    await pumpTeamApp(
      tester,
      memberRepository: repository,
      initialLocation: '/team/new',
    );

    final photoButton = find.byKey(const Key('team_select_photo_button'));
    final rating = find.byKey(const Key('team_form_rating'));
    await tester.ensureVisible(photoButton);
    await tester.ensureVisible(rating);

    expect(photoButton, findsOneWidget);
    expect(rating, findsOneWidget);
    expect(
      tester.getTopLeft(photoButton).dy,
      lessThan(tester.getTopLeft(rating).dy),
    );

    final save = find.byKey(const Key('team_form_save'));
    await tester.ensureVisible(save);
    expect(save, findsOneWidget);
  });
}
