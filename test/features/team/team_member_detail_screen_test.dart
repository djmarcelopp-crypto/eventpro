import 'dart:typed_data';

import 'package:eventpro/features/team/models/team_member.dart';
import 'package:eventpro/features/team/providers/team_image_services_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_team_image_storage_service.dart';
import 'team_test_helpers.dart';

void main() {
  testWidgets('shows initials avatar and default states without extra data', (
    tester,
  ) async {
    await pumpTeamApp(
      tester,
      members: [buildTestMember(id: 'm-1', name: 'Ana Silva')],
      initialLocation: '/team/m-1',
    );

    expect(find.text('DETALHE DO COLABORADOR'), findsOneWidget);
    expect(find.text('INFORMAÇÕES'), findsOneWidget);
    expect(find.text('CONTATO'), findsOneWidget);
    expect(find.text('AVALIAÇÃO PROFISSIONAL'), findsOneWidget);
    expect(find.text('PAGAMENTO'), findsOneWidget);
    expect(find.text('Não avaliado'), findsOneWidget);
    expect(find.text('Não informado'), findsOneWidget);
    expect(
      find.byKey(const Key('team_member_image_placeholder')),
      findsOneWidget,
    );
  });

  testWidgets('shows photo instead of initials when member has one', (
    tester,
  ) async {
    final storage = FakeTeamImageStorageService();
    storage.committedBytes['team/images/ana_1.jpg'] = _tinyPngBytes();

    await pumpTeamApp(
      tester,
      members: [
        buildTestMember(
          id: 'm-1',
          name: 'Ana Silva',
          photoReference: 'team/images/ana_1.jpg',
        ),
      ],
      initialLocation: '/team/m-1',
      extraOverrides: [teamImageStorageProvider.overrideWithValue(storage)],
    );

    expect(
      find.byKey(const Key('team_member_image_placeholder')),
      findsNothing,
    );
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('shows rating label and stars when evaluated', (tester) async {
    await pumpTeamApp(
      tester,
      members: [
        buildTestMember(id: 'm-1', name: 'Ana Silva', professionalRating: 5),
      ],
      initialLocation: '/team/m-1',
    );

    expect(find.text('TOP'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
    expect(find.text('Não avaliado'), findsNothing);
  });

  testWidgets('shows payment details when present', (tester) async {
    await pumpTeamApp(
      tester,
      members: [
        buildTestMember(
          id: 'm-1',
          name: 'Ana Silva',
          pix: 'ana@example.com',
          pixHolderName: 'Ana Souza',
          bank: 'Banco do Brasil',
          agency: '1234-5',
          account: '98765-4',
          accountType: TeamMemberAccountType.checking,
          accountHolderType: TeamMemberAccountHolderType.individual,
        ),
      ],
      initialLocation: '/team/m-1',
    );

    expect(find.text('PIX'), findsOneWidget);
    expect(find.text('ana@example.com'), findsOneWidget);
    expect(find.text('TITULAR DO PIX'), findsOneWidget);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.text('Banco do Brasil'), findsOneWidget);
    expect(find.text('1234-5'), findsOneWidget);
    expect(find.text('98765-4'), findsOneWidget);
    expect(find.text('Corrente'), findsOneWidget);
    expect(find.text('TIPO DE TITULAR'), findsOneWidget);
    expect(find.text('Pessoa Física'), findsOneWidget);
    expect(find.text('Não informado'), findsNothing);
  });

  testWidgets('opens edit screen from detail', (tester) async {
    await pumpTeamApp(
      tester,
      members: [buildTestMember(id: 'm-1', name: 'Ana Silva')],
      initialLocation: '/team/m-1',
    );

    await tester.tap(find.byKey(const Key('team_member_edit_button')));
    await tester.pumpAndSettle();

    expect(find.text('EDITAR COLABORADOR'), findsOneWidget);
  });
}

Uint8List _tinyPngBytes() {
  // 1x1 transparent PNG.
  return Uint8List.fromList([
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
    0x49,
    0x48,
    0x44,
    0x52,
    0x00,
    0x00,
    0x00,
    0x01,
    0x00,
    0x00,
    0x00,
    0x01,
    0x08,
    0x06,
    0x00,
    0x00,
    0x00,
    0x1F,
    0x15,
    0xC4,
    0x89,
    0x00,
    0x00,
    0x00,
    0x0A,
    0x49,
    0x44,
    0x41,
    0x54,
    0x78,
    0x9C,
    0x63,
    0x00,
    0x01,
    0x00,
    0x00,
    0x05,
    0x00,
    0x01,
    0x0D,
    0x0A,
    0x2D,
    0xB4,
    0x00,
    0x00,
    0x00,
    0x00,
    0x49,
    0x45,
    0x4E,
    0x44,
    0xAE,
    0x42,
    0x60,
    0x82,
  ]);
}
