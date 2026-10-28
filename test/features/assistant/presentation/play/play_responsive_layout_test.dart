import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/main.dart';

import '../../../agenda/fakes/agenda_block_repository_test_overrides.dart';
import '../../../catalog/fakes/catalog_repository_test_overrides.dart';
import '../../../clients/fakes/client_repository_test_overrides.dart';
import '../../../contracts/fakes/contracts_repository_test_overrides.dart';
import '../../../financial/fakes/financial_repository_test_overrides.dart';
import '../../../quotes/fakes/quote_repository_test_overrides.dart';
import '../../../settings/fakes/company_profile_repository_test_overrides.dart';

/// DJ PRO AI — guarda de responsividade.
///
/// A referência aprovada (`REF-19 · DJ PRO IA`) é uma tela de três blocos:
/// órbita + saudação, atalhos e compositor. No iPhone o espaço vertical é
/// curto e no iPad a coluna é larga: este teste garante que o bloco inicial
/// continua inteiro (sem overflow e sem atalho cortado) nas quatro
/// apresentações do catálogo. Nenhum dado real é lido.
Widget _app() {
  return ProviderScope(
    overrides: [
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
      agendaWeatherPortProvider.overrideWithValue(null),
    ],
    child: const EventProApp(),
  );
}

Future<void> _openAssistant(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.splash);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
  AppRouter.router.go(AppRoutes.assistant);
  // `pumpAndSettle` pode não assentar em telas com animação contínua
  // (órbita/brilho); dois `pump` com duração fecham a transição.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  // Qualquer overflow de layout chega aqui como exceção do framework.
  expect(tester.takeException(), isNull);
}

const _phone = Size(430, 932);
const _phoneLandscape = Size(932, 430);
const _tablet = Size(834, 1112);
const _desktop = Size(1600, 1000);

const _quickCards = ['AGENDA', 'ORÇAMENTOS', 'OPERAÇÃO', 'ANÁLISE'];

void main() {
  for (final entry in {
    'iPhone retrato 430x932': _phone,
    'iPhone paisagem 932x430': _phoneLandscape,
    'iPad retrato 834x1112': _tablet,
    'desktop 1600x1000': _desktop,
  }.entries) {
    testWidgets('DJ PRO AI — ${entry.key}: tela inicial completa', (
      tester,
    ) async {
      await _openAssistant(tester, entry.value);

      // Abertura aprovada (C5.6): saudação curta + convite, sem parágrafo.
      expect(find.text('DJ PRO AI'), findsWidgets);
      expect(
        find.text(PlayConversationController.welcomeGreetingAt(DateTime.now())),
        findsOneWidget,
      );
      expect(
        find.text(PlayConversationController.welcomePrompt),
        findsOneWidget,
      );
      expect(find.text('Online'), findsOneWidget);

      // Os quatro atalhos da referência continuam presentes e inteiros.
      for (final label in _quickCards) {
        final finder = find.text(label);
        expect(finder, findsOneWidget, reason: 'atalho $label ausente');
        final rect = tester.getRect(finder);
        expect(rect.height, greaterThan(0));
        final viewport = tester.view.physicalSize;
        expect(rect.left, greaterThanOrEqualTo(-0.5));
        expect(rect.right, lessThanOrEqualTo(viewport.width + 0.5));
      }

      // Compositor disponível: sem ele a tela não é utilizável.
      expect(find.text('Pergunte ao DJ PRO AI...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('iPhone: atalho AGENDA abre a Agenda e o retorno volta ao DJ', (
    tester,
  ) async {
    await _openAssistant(tester, _phone);

    await tester.tap(find.text('AGENDA'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    // O atalho troca de DESTINO do shell (não empilha): a Agenda entra no
    // lugar do DJ e a barra inferior continua visível.
    expect(AppRouter.router.state.matchedLocation, AppRoutes.agenda);

    // O retorno é pela barra inferior, exatamente como no iPhone.
    final barAssistant = find.descendant(
      of: find.byKey(const Key('app_shell_bottom_bar')),
      matching: find.text('DJ PRO AI'),
    );
    await tester.tap(barAssistant.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(AppRouter.router.state.matchedLocation, AppRoutes.assistant);
    expect(
      find.text(PlayConversationController.welcomePrompt),
      findsOneWidget,
    );
  });
}
