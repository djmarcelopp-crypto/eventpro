import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:eventpro/app/providers/play_module_query_provider.dart';
import 'package:eventpro/features/agenda/agenda_block_detail_screen.dart';
import 'package:eventpro/features/agenda/agenda_screen.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_block_repository.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/new_agenda_block_screen.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/models/agenda_weather.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_clock_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/agenda/providers/agendapro_demo_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/services/agenda_tools_query_port.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/core/theme/app_theme.dart';
import 'package:eventpro/main.dart';

import 'fakes/agenda_block_repository_test_overrides.dart';
import 'fakes/fake_agenda_block_repository.dart';
import '../quotes/fakes/fake_quote_repository.dart';

const _locale = Locale('pt', 'BR');

/// Builds a [ProviderContainer] with quotes and agenda blocks hydrated, and
/// pumps a minimal router covering `/agenda`, `/agenda/new`, `/agenda/:id`,
/// `/agenda/:id/edit` plus a placeholder `/quotes/:id` route (isolated from
/// the real [QuoteDetailScreen] dependencies, which are out of scope here).
Future<ProviderContainer> pumpAgendaApp(
  WidgetTester tester, {
  List<Quote> quotes = const [],
  List<AgendaBlock> blocks = const [],
  String initialLocation = '/agenda',
  AgendaBlockRepository? repository,
  List<Override> extraOverrides = const [],
  bool hydrateBlocks = true,
  bool settleAfterPump = true,
  ThemeData? theme,
  // Defaults to false so existing functional tests exercise real data. The
  // runtime default of the AgendaPRO is REAL (persisted data); tests that need
  // the locked 08/08 MASTER scenario pass [commercialMode: true].
  bool commercialMode = false,
  /// Fonte de clima exibida pelo cartão da coluna de contexto.
  ///
  /// O padrão é `null` = SEM leitura. A cadeia real do clima abre arquivo
  /// (path_provider) e faz HTTP: são efeitos de plataforma que, dentro da zona
  /// de fake-async do `testWidgets`, NUNCA completam. O cartão ficava no estado
  /// "Lendo a previsão…" para sempre, o `CircularProgressIndicator` mantinha um
  /// ticker ativo e `pumpAndSettle` estourava por timeout — a causa dos testes
  /// de Agenda travados. O próprio `agendaWeatherPortProvider` declara que o
  /// harness deve sobrescrevê-lo; aqui só se isola o efeito externo, nenhuma
  /// regra da Agenda é afetada.
  AgendaWeatherPort? weatherPort,
  /// Data "de hoje" fixada nos testes de fonte REAL. A Agenda abre SEMPRE na
  /// data atual do sistema; para os testes que semeiam dados em datas fixas
  /// serem determinísticos (independentes do dia em que a suíte roda), passe
  /// aqui o dia que deve valer como "hoje".
  DateTime? today,
}) async {
  final container = ProviderContainer(
    overrides: [
      agendaCommercialModeProvider.overrideWith(
        AgendaCommercialModeNotifier.new,
      ),
      // Cenário MASTER congelado: o relógio é fixado em 08/08/2026 para os
      // testes do modo COMMERCIAL permanecerem determinísticos (em produção a
      // Agenda abre na data atual do sistema).
      if (commercialMode) ...{
        agendaBlockClockProvider.overrideWithValue(
          () => commercialReferenceDate,
        ),
      },
      // Fonte REAL: fixa o "hoje" quando o teste pede uma data determinística.
      if (!commercialMode && today != null) ...{
        agendaBlockClockProvider.overrideWithValue(() => today),
      },
      ...agendaBlockRepositoryOverrides(
        repository:
            repository ?? FakeAgendaBlockRepository(initialBlocks: blocks),
      ),
      // Clima: efeito de plataforma isolado (ver [weatherPort]). Sem isto a
      // leitura real nunca completa no fake-async e o spinner gira para sempre.
      agendaWeatherPortProvider.overrideWithValue(weatherPort),
      // A pesquisa rápida da Agenda (e as ferramentas de leitura do DJ PRO AI)
      // consultam o MESMO `AgendaQueryService`, que lê blocos E orçamentos.
      // Sem este override o repositório Drift real seria construído no teste e
      // a consulta nunca completaria.
      quoteRepositoryProvider.overrideWithValue(
        FakeQuoteRepository(initialQuotes: quotes),
      ),
      // A pesquisa rápida ancora no DIA EM FOCO da Agenda. As ferramentas de
      // leitura do DJ PRO AI filtram "já passou" pelo relógio delas — aqui ele
      // recebe o MESMO dia fixado do teste, para o resultado ser determinístico.
      playAgendaToolsProvider.overrideWith(
        (ref) => LocalAgendaTools(
          AgendaQueryService(
            ref.watch(agendaBlockRepositoryProvider),
            ref.watch(quoteRepositoryProvider),
          ),
          clock: () => today ?? DateTime.now(),
        ),
      ),
      // A pesquisa rápida lê pelo MESMO port de consulta modular do DJ PRO AI.
      // Ele compõe adaptadores de TODOS os módulos (clientes/estoque/orçamentos)
      // e, no teste, construir esses repositórios toca o Drift real. Aqui o port
      // é recomposto SOBRE a MESMA classe de produção (`AgendaToolsQueryPort`),
      // servindo só a Agenda — que é tudo o que a caixa consulta. Nenhum
      // resultado é inventado: o delegado apenas declara os outros módulos
      // indisponíveis, e a caixa nunca os alcança (encaminha antes).
      playModuleQueryPortProvider.overrideWith(
        (ref) => AgendaToolsQueryPort(
          _AgendaOnlyDelegate(),
          agendaTools: ref.watch(playAgendaToolsProvider),
        ),
      ),
      ...extraOverrides,
    ],
  );
  addTearDown(container.dispose);
  if (commercialMode) {
    container.read(agendaCommercialModeProvider.notifier).setCommercial(true);
  }

  container.read(quotesProvider.notifier).hydrate(quotes);
  if (hydrateBlocks) {
    await container.read(agendaBlocksProvider.future);
    container.read(agendaBlocksProvider.notifier).hydrate(blocks);
  }

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/dashboard',
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('dashboard-placeholder'))),
      ),
      GoRoute(
        path: '/agenda',
        builder: (context, state) => const AgendaScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => NewAgendaBlockScreen(
              duplicateSource: state.extra is AgendaBlock
                  ? (state.extra as AgendaBlock)
                  : null,
            ),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                AgendaBlockDetailScreen(blockId: state.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) =>
                    NewAgendaBlockScreen(blockId: state.pathParameters['id']),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('settings-placeholder'))),
      ),
      GoRoute(
        path: '/settings/company',
        builder: (context, state) => const Scaffold(
          body: Center(child: Text('settings-company-placeholder')),
        ),
      ),
      GoRoute(
        path: '/assistant',
        builder: (context, state) => const Scaffold(
          body: Center(child: Text('assistant-placeholder')),
        ),
      ),
      GoRoute(
        path: '/quotes/:id',
        builder: (context, state) =>
            Scaffold(body: Text('quote-detail-${state.pathParameters['id']}')),
      ),
    ],
  );

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        scaffoldMessengerKey: EventProApp.scaffoldMessengerKey,
        routerConfig: router,
        theme: theme ?? AppTheme.darkTheme,
        locale: _locale,
        supportedLocales: const [_locale],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    ),
  );

  if (settleAfterPump) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return container;
}

/// Restringe um finder ao painel AGENDA DO DIA.
///
/// Com a composição MASTER (Agenda do Dia + CALENDÁRIO + PRÓXIMOS EVENTOS +
/// DJ PRO AI), o MESMO compromisso pode aparecer em DOIS lugares: na Agenda do
/// Dia e no bloco PRÓXIMOS EVENTOS. Testes que falam da Agenda do Dia devem
/// dizer isso explicitamente.
Finder inAgendaDayPanel(Finder matching) => find.descendant(
  of: find.byKey(const Key('agenda_day_details')),
  matching: matching,
);

/// Fills the title (and optional notes) fields, then drives the start/end
/// date and time pickers by accepting their pre-selected defaults (tapping
/// "OK" twice per field), mirroring the pattern already used for the
/// client's birthday picker.
///
/// [startDay]/[endDay] permitem escolher um DIA específico no calendário do
/// picker (ex.: HOJE e AMANHÃ); quando omitidos, o teste aceita o dia
/// pré-selecionado — o comportamento anterior dos testes permanece igual.
Future<void> fillAgendaBlockForm(
  WidgetTester tester, {
  required String title,
  String? notes,
  DateTime? startDay,
  DateTime? endDay,
}) async {
  await tester.enterText(
    find.byKey(const Key('agenda_block_title_field')),
    title,
  );
  if (notes != null) {
    await tester.enterText(
      find.byKey(const Key('agenda_block_notes_field')),
      notes,
    );
  }
  await tester.pumpAndSettle();

  await _pickDateTime(tester, const Key('agenda_block_start_field'), startDay);
  await _pickDateTime(tester, const Key('agenda_block_end_field'), endDay);
}

Future<void> _pickDateTime(
  WidgetTester tester,
  Key fieldKey,
  DateTime? day,
) async {
  await tester.tap(find.byKey(fieldKey));
  await tester.pumpAndSettle();
  expect(find.byType(DatePickerDialog), findsOneWidget);
  if (day != null) {
    await _selectDayInPicker(tester, day);
  }
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  expect(find.byType(TimePickerDialog), findsOneWidget);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

/// Clica no dia [day] dentro do calendário do picker.
///
/// O calendário abre no mês de referência do formulário — e esse mês NÃO é
/// necessariamente o do alvo: se hoje é o último dia do mês, "amanhã" cai no
/// mês seguinte. Por isso a página é virada até o mês do alvo ficar visível,
/// comparando o cabeçalho com o rótulo gerado pela PRÓPRIA localização do app
/// (`MaterialLocalizations.formatMonthYear`) — nada de nome de mês escrito à
/// mão, que quebraria em outra locale.
///
/// A versão anterior procurava somente pelo NÚMERO do dia e só virava a página
/// quando ele não existia no mês visível. Isso nunca acontece: o dia "1" existe
/// em TODOS os meses, então a busca encontrava o "1" do mês errado e clicava
/// nele. O bug ficava latente e só aparecia quando o alvo caía em outro mês —
/// por exemplo, em 30/09, "amanhã" (01/10) virava 01/09.
Future<void> _selectDayInPicker(WidgetTester tester, DateTime day) async {
  final dialog = find.byType(DatePickerDialog);
  final localizations = MaterialLocalizations.of(tester.element(dialog));
  final targetLabel = localizations.formatMonthYear(day);

  bool targetMonthIsVisible() => find
      .descendant(of: dialog, matching: find.text(targetLabel))
      .evaluate()
      .isNotEmpty;

  // Avança primeiro (o caso comum: o alvo é hoje ou amanhã). Se ainda não
  // apareceu, procura para trás — passando pelo ponto de partida no caminho.
  // Os limites existem apenas para não girar indefinidamente.
  for (var i = 0; i < 12 && !targetMonthIsVisible(); i++) {
    await _turnMonthPage(tester, dialog, forward: true);
  }
  for (var i = 0; i < 24 && !targetMonthIsVisible(); i++) {
    await _turnMonthPage(tester, dialog, forward: false);
  }

  expect(
    targetMonthIsVisible(),
    isTrue,
    reason:
        'o mês de "${day.day.toString().padLeft(2, '0')}/'
        '${day.month.toString().padLeft(2, '0')}/${day.year}" precisa estar '
        'visível no picker antes de escolher o dia',
  );

  final cell = find.descendant(of: dialog, matching: find.text('${day.day}'));
  expect(cell, findsWidgets, reason: 'o dia ${day.day} existe no picker');
  await tester.tap(cell.first);
  await tester.pumpAndSettle();
}

/// Vira uma página de mês no calendário do picker.
Future<void> _turnMonthPage(
  WidgetTester tester,
  Finder dialog, {
  required bool forward,
}) async {
  await tester.tap(
    find.descendant(
      of: dialog,
      matching: find.byIcon(
        forward ? Icons.chevron_right : Icons.chevron_left,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapAgendaSaveButton(WidgetTester tester) async {
  final saveButton = find.byKey(const Key('agenda_block_save_button'));
  await tester.ensureVisible(saveButton);
  await tester.pumpAndSettle();
  await tester.tap(saveButton);
  await tester.pumpAndSettle();
}

/// Delegado do [AgendaToolsQueryPort] usado SÓ nos testes da Agenda: declara os
/// outros módulos indisponíveis em vez de construir os adaptadores reais (que
/// tocam o Drift/`path_provider` no ambiente de teste). A pesquisa rápida da
/// Agenda nunca alcança este delegado — ela encaminha para a tela do DJ PRO AI
/// antes de consultar qualquer coisa que não seja Agenda.
class _AgendaOnlyDelegate implements PlayModuleQueryPort {
  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    return PlayModuleQueryResult(
      module: request.module,
      kind: PlayModuleQueryResultKind.capabilityDisabled,
    );
  }
}
