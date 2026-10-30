import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/clients/client_type.dart';
import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/main.dart';

import '../agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../catalog/fakes/catalog_repository_test_overrides.dart';
import '../clients/fakes/client_repository_test_overrides.dart';
import '../clients/fakes/fake_client_repository.dart';
import '../contracts/fakes/contracts_repository_test_overrides.dart';
import '../quotes/fakes/quote_repository_test_overrides.dart';
import '../settings/fakes/company_profile_repository_test_overrides.dart';

Client _client({
  required String id,
  required String name,
  ClientType type = ClientType.individual,
  DateTime? createdAt,
  DateTime? birthday,
}) {
  return Client(
    id: id,
    createdAt: createdAt ?? DateTime.now(),
    type: type,
    name: name,
    birthday: birthday,
  );
}

Future<void> _openClientsScreen(
  WidgetTester tester, {
  required List<Client> clients,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...clientRepositoryOverrides(
          repository: FakeClientRepository(initialClients: clients),
        ),
        ...companyProfileRepositoryOverrides(),
        ...catalogRepositoryOverrides(),
        ...contractBootstrapOverrides(),
        ...quoteRepositoryOverrides(),
        ...agendaBlockRepositoryOverrides(),
      ],
      child: const EventProApp(),
    ),
  );
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();

  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();

  // A tela de Clientes é o alvo deste teste — não a navegação do chassi. Ir
  // pela rota mantém o teste válido em qualquer layout do shell (a barra
  // inferior é exclusiva de retrato e o harness abre em 800 × 600).
  //
  // A janela já entra no tamanho que as asserções usam: renderizar a lista em
  // 800 × 600 no caminho era um estado intermediário do teste, não um cenário
  // do produto. Retrato e abaixo do breakpoint da leitura ampliada (820), para
  // o teste medir a LISTA — não o painel lateral de paisagem.
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppRouter.router.go(AppRoutes.clients);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Lista exibe contador real, destaques e TODOS OS CLIENTES', (
    tester,
  ) async {
    final now = DateTime.now();
    final clients = [
      _client(id: 'a', name: 'Ana Souza', createdAt: now),
      _client(
        id: 'b',
        name: 'Bruno Lima',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      _client(
        id: 'c',
        name: 'Carla Reis',
        createdAt: now.subtract(const Duration(days: 2)),
        birthday: DateTime(1990, now.month, 10),
      ),
      _client(
        id: 'd',
        name: 'Diego Alves',
        createdAt: now.subtract(const Duration(days: 30)),
        birthday: DateTime(1991, now.month, 20),
      ),
      _client(
        id: 'e',
        name: 'Eduarda Prado',
        type: ClientType.company,
        createdAt: now.subtract(const Duration(days: 40)),
      ),
    ];

    await _openClientsScreen(tester, clients: clients);

    // Cabeçalho premium: identificador COMERCIAL + título "Clientes". A
    // contagem saiu do topo; o total continua na seção TODOS OS CLIENTES.
    expect(find.text('COMERCIAL'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Clientes')),
      findsOneWidget,
    );
    expect(find.text('ÚLTIMOS CADASTRADOS'), findsOneWidget);
    expect(find.text('ANIVERSARIANTES DO MÊS'), findsOneWidget);
    expect(find.text('TODOS OS CLIENTES'), findsOneWidget);

    // Destaques: recentes (Ana, Bruno, Carla) e aniversariantes do mês
    // (Carla e Diego — um cliente recente também aparece no painel de
    // aniversário; são informações distintas).
    // Cada destaque também aparece em "TODOS OS CLIENTES" (lista completa).
    expect(find.text('Ana Souza'), findsWidgets);
    expect(find.text('Bruno Lima'), findsWidgets);
    expect(find.text('Carla Reis'), findsWidgets);
    expect(find.text('Diego Alves'), findsWidgets);

    // Cliente sem destaque aparece apenas uma vez, em TODOS OS CLIENTES.
    expect(find.text('Eduarda Prado'), findsOneWidget);
  });

  testWidgets('Aniversariante com dia+mês hoje exibe badge "Hoje"', (
    tester,
  ) async {
    final now = DateTime.now();
    final clients = [
      _client(id: 'r1', name: 'Recente 1', createdAt: now),
      _client(
        id: 'r2',
        name: 'Recente 2',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      _client(
        id: 'r3',
        name: 'Recente 3',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      _client(
        id: 'a',
        name: 'Ana Souza',
        createdAt: now.subtract(const Duration(days: 30)),
        birthday: DateTime(2000, now.month, now.day),
      ),
    ];

    await _openClientsScreen(tester, clients: clients);

    expect(find.text('ANIVERSARIANTES DO MÊS'), findsOneWidget);
    expect(find.text('Ana Souza'), findsWidgets);
    // O badge "Hoje" aparece no tile de aniversariante e também no tile de
    // cliente cadastrado hoje ("ÚLTIMOS CADASTRADOS").
    expect(
      find.descendant(
        of: find.byKey(const Key('birthday_client_a')),
        matching: find.text('Hoje'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Aniversariante com mesmo mês mas dia diferente não exibe "Hoje"',
    (tester) async {
      final now = DateTime.now();
      final otherDay = now.day == 1 ? 2 : now.day - 1;
      final clients = [
        _client(id: 'r1', name: 'Recente 1', createdAt: now),
        _client(
          id: 'r2',
          name: 'Recente 2',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _client(
          id: 'r3',
          name: 'Recente 3',
          createdAt: now.subtract(const Duration(days: 2)),
        ),
        _client(
          id: 'a',
          name: 'Bruno Lima',
          createdAt: now.subtract(const Duration(days: 30)),
          birthday: DateTime(1990, now.month, otherDay),
        ),
      ];

      await _openClientsScreen(tester, clients: clients);

      expect(find.text('ANIVERSARIANTES DO MÊS'), findsOneWidget);
      expect(find.text('Bruno Lima'), findsWidgets);
      expect(
        find.descendant(
          of: find.byKey(const Key('birthday_client_a')),
          matching: find.text('Hoje'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Cenário do PO: aniversariante recente aparece em ANIVERSARIANTES DO MÊS',
    (tester) async {
      final now = DateTime.now();
      // Mesma composição do banco real validado pelo PO: poucos clientes,
      // todos criados recentemente, dois com aniversário no mês atual.
      final clients = [
        _client(
          id: 'testanderson',
          name: 'TESTANDERSON',
          createdAt: now.subtract(const Duration(hours: 2)),
          birthday: DateTime(2012, now.month, now.day),
        ),
        _client(
          id: 'teste',
          name: 'Teste',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        _client(
          id: 'ana',
          name: 'Ana Souza',
          createdAt: now.subtract(const Duration(days: 2)),
          birthday: DateTime(2000, now.month, now.day),
        ),
      ];

      await _openClientsScreen(tester, clients: clients);

      expect(find.text('ANIVERSARIANTES DO MÊS'), findsOneWidget);
      expect(find.text('Nenhum aniversariante neste mês'), findsNothing);
      // Ana Souza aparece no painel de aniversariantes (e também em recentes).
      expect(
        find.descendant(
          of: find.byKey(const Key('birthday_client_ana')),
          matching: find.text('Ana Souza'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('birthday_client_testanderson')),
          matching: find.text('TESTANDERSON'),
        ),
        findsOneWidget,
      );
      // Aniversário exatamente hoje exibe o badge "Hoje".
      expect(
        find.descendant(
          of: find.byKey(const Key('birthday_client_ana')),
          matching: find.text('Hoje'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Busca filtra a lista e esconde os destaques', (tester) async {
    final now = DateTime.now();
    final clients = [
      _client(id: 'a', name: 'Ana Souza', createdAt: now),
      _client(
        id: 'b',
        name: 'Bruno Lima',
        createdAt: now.subtract(const Duration(days: 40)),
      ),
    ];

    await _openClientsScreen(tester, clients: clients);

    await tester.enterText(
      find.byKey(const Key('client_search_field')),
      'Bruno',
    );
    await tester.pumpAndSettle();

    expect(find.text('Bruno Lima'), findsOneWidget);
    expect(find.text('Ana Souza'), findsNothing);
    expect(find.text('ÚLTIMOS CADASTRADOS'), findsNothing);
    expect(find.text('1 resultado'), findsOneWidget);
  });

  testWidgets('Filtro por tipo Pessoa Jurídica isola empresas', (tester) async {
    final now = DateTime.now();
    final clients = [
      _client(id: 'a', name: 'Ana Souza', createdAt: now),
      _client(
        id: 'b',
        name: 'Empresa XYZ',
        type: ClientType.company,
        createdAt: now.subtract(const Duration(days: 40)),
      ),
    ];

    await _openClientsScreen(tester, clients: clients);

    await tester.tap(find.byKey(const Key('client_filter_company')));
    await tester.pumpAndSettle();

    expect(find.text('Empresa XYZ'), findsOneWidget);
    expect(find.text('Ana Souza'), findsNothing);
    expect(find.text('ÚLTIMOS CADASTRADOS'), findsNothing);
  });

  testWidgets('Paginação navega entre páginas sobre dados reais', (
    tester,
  ) async {
    final now = DateTime.now();
    final clients = [
      _client(id: 'a', name: 'Ana Souza', createdAt: now),
      _client(
        id: 'p1',
        name: 'Cliente 1',
        createdAt: now.subtract(const Duration(days: 10)),
      ),
      _client(
        id: 'p2',
        name: 'Cliente 2',
        createdAt: now.subtract(const Duration(days: 11)),
      ),
      for (var i = 0; i < 10; i++)
        _client(
          id: 'o$i',
          name: 'Antigo $i',
          createdAt: now.subtract(Duration(days: 20 + i)),
        ),
    ];

    await _openClientsScreen(tester, clients: clients);

    expect(find.text('COMERCIAL'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Clientes')),
      findsOneWidget,
    );
    // O pool de TODOS OS CLIENTES contém todos os 13 clientes → 2 páginas de 8.
    expect(find.text('Mostrando 1–8 de 13 clientes'), findsOneWidget);

    await tester.tap(find.byKey(const Key('client_pagination_next')));
    await tester.pumpAndSettle();

    expect(find.text('Mostrando 9–13 de 13 clientes'), findsOneWidget);
  });
}
