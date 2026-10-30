import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/core/navigation/app_shell_bottom_bar.dart';
import 'package:eventpro/core/navigation/app_shell_destination.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/main.dart';

import '../features/agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../features/catalog/fakes/catalog_repository_test_overrides.dart';
import '../features/clients/fakes/client_repository_test_overrides.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/financial/fakes/financial_repository_test_overrides.dart';
import '../features/quotes/fakes/quote_repository_test_overrides.dart';
import '../features/settings/fakes/company_profile_repository_test_overrides.dart';

/// HOMOLOGAÇÃO INTEGRADA — navegação mobile com as TELAS REAIS.
///
/// O `app_shell_test` valida o chassi com telas de teste (rápido e isolado).
/// Este teste sobe o `EventProApp` real com repositórios em memória e percorre
/// os cinco destinos da barra, a gaveta, uma rota empilhada e a paisagem —
/// exatamente o caminho do usuário no iPhone. Nenhum dado real é lido.
Widget _app() {
  return ProviderScope(
    overrides: [
      // Banco em MEMÓRIA: nenhum arquivo real é aberto (path_provider não
      // existe no ambiente de teste e o app não pode tocar dado de produção).
      appDatabaseProvider.overrideWith((ref) {
        final database = AppDatabase.open(executor: NativeDatabase.memory());
        ref.onDispose(database.close);
        return database;
      }),
      ...clientRepositoryOverrides(),
      ...companyProfileRepositoryOverrides(),
      ...catalogRepositoryOverrides(),
      ...contractBootstrapOverrides(),
      ...quoteRepositoryOverrides(),
      ...agendaBlockRepositoryOverrides(),
      ...financialRepositoryOverrides(),
      // Mesmo isolamento do harness da Agenda: sem isto o cartão de clima abre
      // path_provider/Open-Meteo dentro da zona de fake-async e o
      // pumpAndSettle nunca assenta (regressão documentada em e417745).
      agendaWeatherPortProvider.overrideWithValue(null),
    ],
    child: const EventProApp(),
  );
}

Future<void> _boot(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
  // O fluxo real tem DUAS etapas: "Entrar" na abertura e depois a confirmação
  // na tela de acesso. Sem a segunda, o teste parava no login e nada do shell
  // existia — era o motivo dos cinco cenários falharem na primeira asserção.
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
  // O acesso é rolável: em paisagem (932 × 430) o botão fica abaixo da dobra e
  // sem o `ensureVisible` o toque cairia fora do widget.
  final enter = find.byKey(const Key('login_entrar'));
  await tester.ensureVisible(enter);
  await tester.pumpAndSettle();
  await tester.tap(enter);
  await tester.pumpAndSettle();
}

Finder _barItem(String label) => find.descendant(
  of: find.byKey(const Key('app_shell_bottom_bar')),
  matching: find.text(label),
);

Future<void> _tapBar(WidgetTester tester, String label) async {
  await tester.tap(_barItem(label));
  // `pump` com duração fixa (não `pumpAndSettle`): telas reais podem manter
  // animações contínuas (shimmer de carregamento) e o settle nunca chegaria.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('iPhone: percorre os 4 destinos da barra com as telas reais', (
    tester,
  ) async {
    await _boot(tester, const Size(430, 932));

    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);
    expect(find.text('Entrar'), findsNothing);

    // 1 — Visão Geral (home)
    expect(find.byKey(const Key('dashboard_mobile_scroll')), findsOneWidget);

    // 2 — Agenda
    await _tapBar(tester, 'Agenda');
    expect(find.byKey(const Key('agenda_mobile_scroll')), findsWidgets);
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);

    // 3 — Orçamentos (tela real; banco em memória está vazio)
    await _tapBar(tester, 'Orçamentos');
    expect(find.byKey(const Key('quotes_empty_state')), findsOneWidget);

    // 4 — Financeiro
    await _tapBar(tester, 'Financeiro');
    expect(find.text('Financeiro'), findsWidgets);
    expect(find.byKey(const Key('financial_new_entry_button')), findsWidgets);

    // O DJ PRO AI não é mais item fixo da barra: a barra tem QUATRO destinos,
    // e o módulo continua acessível pela gaveta (índice completo).
    expect(
      find.descendant(
        of: find.byKey(const Key('app_shell_bottom_bar')),
        matching: find.text('DJ PRO AI'),
      ),
      findsNothing,
    );

    // Volta para a home pelo primeiro item.
    await _tapBar(tester, 'Visão Geral');
    expect(find.byKey(const Key('dashboard_mobile_scroll')), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('iPhone: gaveta preserva os 15 destinos e alcança Clientes', (
    tester,
  ) async {
    await _boot(tester, const Size(430, 932));

    await tester.tap(find.byKey(const Key('dashboard_mobile_menu')));
    await tester.pumpAndSettle();

    // O índice completo continua na gaveta (que rola: são quinze destinos).
    final drawer = find.byType(Drawer);
    expect(find.text('OPPER PRO'), findsWidgets);
    for (final destination in appShellDestinations) {
      final item = find.descendant(
        of: drawer,
        matching: find.text(destination.label),
      );
      await tester.scrollUntilVisible(
        item,
        60,
        scrollable: find
            .descendant(of: drawer, matching: find.byType(Scrollable))
            .first,
      );
      expect(item, findsWidgets, reason: '"${destination.label}" na gaveta');
    }

    await tester.tap(
      find.descendant(of: find.byType(Drawer), matching: find.text('Clientes')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('clients_empty_state')), findsOneWidget);
    // Clientes é um dos quatro atalhos padrão: a barra permanece e o item
    // correto fica em destaque (nada de destaque falso).
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);
    expect(appShellBottomBarSelectedIndex(AppRoutes.clients), isNot(-1));

    expect(tester.takeException(), isNull);
  });

  testWidgets('iPhone: formulário empilhado esconde a barra e o retorno a '
      'devolve', (tester) async {
    await _boot(tester, const Size(430, 932));

    await _tapBar(tester, 'Agenda');
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);

    // Abre o formulário real de compromisso (rota empilhada).
    final newCommitment = find.text('Novo evento').first;
    await tester.ensureVisible(newCommitment);
    await tester.pumpAndSettle();
    await tester.tap(newCommitment);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      find.byKey(const Key('app_shell_bottom_bar')),
      findsNothing,
      reason: 'formulário tem rodapé próprio; barra seria duplicação',
    );

    // Volta à Agenda: a barra retorna com o item correto em destaque.
    AppRouter.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);
    expect(find.byKey(const Key('agenda_mobile_scroll')), findsWidgets);

    expect(tester.takeException(), isNull);
  });

  testWidgets('paisagem/janela baixa: sem barra inferior', (tester) async {
    await _boot(tester, const Size(932, 430));

    // 932px de largura já entra na faixa do rail (>=900): a barra inferior é
    // exclusiva do retrato compacto, como a prancha master define.
    expect(find.byKey(const Key('app_shell_bottom_bar')), findsNothing);
    expect(find.byKey(const Key('app_shell_rail')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('iPad retrato: barra presente e Agenda sem overflow', (
    tester,
  ) async {
    await _boot(tester, const Size(834, 1112));

    expect(find.byKey(const Key('app_shell_bottom_bar')), findsOneWidget);
    await _tapBar(tester, 'Agenda');
    // Em 834 de largura a Agenda já não usa a composição empilhada (o
    // breakpoint é 700): a tela é o calendário da composição larga. O que este
    // cenário garante é a barra no iPad e a Agenda abrindo sem overflow.
    expect(find.byKey(const Key('agenda_calendar')), findsWidgets);
    expect(
      find.byKey(const Key('agenda_bottom_padding')),
      findsNothing,
      reason: 'a composição da Agenda já reserva o rodapé da barra no shell',
    );
    expect(tester.takeException(), isNull);
  });
}
