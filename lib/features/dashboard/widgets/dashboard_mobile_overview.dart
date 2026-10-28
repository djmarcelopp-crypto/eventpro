import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/navigation/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../agenda/models/agenda_occupancy.dart';
import '../../agenda/models/agenda_weather.dart';
import '../../agenda/providers/agenda_weather_provider.dart';
import '../../agenda/widgets/agenda_weather_location_dialog.dart';
import '../../quotes/utils/quote_money_display.dart';
import '../models/dashboard_alert.dart';
import '../models/dashboard_operations_snapshot.dart';

/// Visão Geral — composição MOBILE (iPhone / Android).
///
/// FONTE DE VERDADE desta composição:
/// `Painel premium de eventos OPPERPRO.png` (referência oficial do Painel,
/// 941 × 1671 px, área útil da tela em 874 × 1568 px).
///
/// A ordem, os agrupamentos, as proporções e o acabamento são os da prancha —
/// não há reinterpretação, simplificação nem layout alternativo:
///
///   1. cabeçalho com o **lockup oficial completo** (engrenagem + lettering +
///      "INTELIGÊNCIA PARA EVENTOS") centralizado e o menu à esquerda;
///   2. saudação em duas linhas (serifa: "Boa tarde," clara e o primeiro nome
///      em dourado) e o **cartão de clima** à direita, com ícone destacado,
///      temperatura, condição e cidade;
///   3. frase de apoio em largura inteira;
///   4. HOJE — linha de tempo (hora de início branca, ponto e régua dourados,
///      hora de fim cinza) com "Ver agenda";
///   5. RESUMO DO DIA — três indicadores em linha, separados por filetes;
///   6. ATENÇÃO — pendências reais do dia, com ícone em tile e "Ver todas".
///
/// **Sem "Próximo evento" e sem "Últimas atividades".** O Painel de referência
/// não tem esses blocos: o próximo compromisso já aparece na linha do tempo de
/// hoje e o histórico vive na Agenda e no Financeiro, onde tem contexto.
///
/// **Sem bloco de "Acesso rápido".** Os atalhos são personalizáveis e vivem na
/// barra de navegação inferior ([AppShellBottomBar] + `app_shell_shortcuts`):
/// quatro vagas escolhidas pelo usuário, com "Visão Geral" fixa. Ter os mesmos
/// atalhos em dois lugares era duplicação — e, para o público 45+, ruído.
///
/// Somente apresentação: nenhum provider, consulta, cálculo, rota ou regra de
/// negócio é criado, alterado ou removido. Todos os módulos seguem acessíveis —
/// pela barra inferior e pela gaveta do shell (índice completo).
class DashboardMobileOverview extends ConsumerStatefulWidget {
  const DashboardMobileOverview({
    super.key,
    required this.snapshot,
    required this.companyLine,
  });

  final DashboardOperationsSnapshot snapshot;
  final String companyLine;

  /// Limite abaixo do qual a composição mobile é usada.
  static const double breakpoint = 700.0;

  @override
  ConsumerState<DashboardMobileOverview> createState() =>
      _DashboardMobileOverviewState();
}

class _DashboardMobileOverviewState
    extends ConsumerState<DashboardMobileOverview> {
  bool _showAllKpis = false;

  /// Âncora real do bloco "Atenção".
  final GlobalKey _alertsKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final topInset = mq.viewPadding.top;
    final now = DateTime.now();

    final extraStats = _allStats(s)
        .where((stat) => !_summaryStats(s).any((m) => m.key == stat.key))
        .toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        // SEM folga elástica: a prancha é uma composição de altura fixa e os
        // intervalos entre blocos são os medidos nela, ponto a ponto. O que
        // sobra de altura em um iPhone mais alto fica no FIM da tela — nada é
        // esticado, redistribuído nem centralizado.
        //
        // Topo: no aparelho, a área segura manda (o conteúdo nunca invade a
        // barra de status). Onde não há área segura — harness de evidência,
        // janela sem notch — vale a folga da prancha (44 px).
        final topPad = topInset > _Plate.topSlack
            ? topInset
            : _Plate.topSlack;
        final hPad = _Plate.hPad(width);

        return ListView(
          key: const Key('dashboard_mobile_scroll'),
          padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, _Plate.bottomSlack),
          children: [
            // 1 — MARCA ------------------------------------------------------
            const _BrandHeader(),
            const SizedBox(height: _Plate.gapBrand),

            // 2 — SAUDAÇÃO E CLIMA -------------------------------------------
            _GreetingBlock(name: widget.companyLine, date: now),
            const SizedBox(height: _Plate.gapGreeting),
            const _SupportLine(),

            // 3 — HOJE --------------------------------------------------------
            const SizedBox(height: _Plate.gapToday),
            _SectionLabel(
              'Hoje',
              actionLabel: 'Ver agenda',
              onAction: () => context.go(AppRoutes.agenda),
            ),
            const SizedBox(height: _Plate.gapHeading),
            _TodayTimeline(
              events: s.eventsToday,
              onOpenAgenda: () => context.go(AppRoutes.agenda),
            ),

            // 4 — RESUMO DO DIA -----------------------------------------------
            const SizedBox(height: _Plate.gapResumo),
            _SectionLabel(
              'Resumo do dia',
              actionLabel: _showAllKpis ? 'Ocultar' : 'Ver detalhes',
              onAction: () => setState(() => _showAllKpis = !_showAllKpis),
            ),
            const SizedBox(height: _Plate.gapHeading),
            _SummaryCard(stats: _summaryStats(s)),
            if (_showAllKpis) ...[
              const SizedBox(height: 6),
              _ExtraStats(stats: extraStats),
            ],

            // 5 — ATENÇÃO -----------------------------------------------------
            if (s.alerts.isNotEmpty) ...[
              const SizedBox(height: _Plate.gapAtencao),
              _SectionLabel(
                'Atenção',
                actionLabel: 'Ver todas',
                onAction: _alertsRoute(s.alerts) == null
                    ? null
                    : () => context.go(_alertsRoute(s.alerts)!),
              ),
              const SizedBox(height: _Plate.gapHeading),
              _AlertsCard(key: _alertsKey, alerts: s.alerts),
            ],
          ],
        );
      },
    );
  }

  /// Rota real da primeira pendência que declara destino. Serve para o
  /// "Ver todas" da prancha — nunca inventa navegação: sem rota, a ação some.
  static String? _alertsRoute(List<DashboardAlert> alerts) {
    for (final alert in alerts) {
      final route = alert.route?.trim();
      if (route != null && route.isNotEmpty) return route;
    }
    return null;
  }

  /// Três indicadores do Painel, no "Resumo do dia". Mesmos dados do indicador
  /// completo (`_allStats`) — nada é recalculado. Rótulos em caixa de frase,
  /// como na referência ("Eventos", "Orçamento", "Receita prevista").
  List<_Stat> _summaryStats(DashboardOperationsSnapshot s) => [
    _Stat(
      key: 'dashboard_mobile_kpi_events',
      label: 'Eventos',
      value: '${s.eventsToday.length}',
      icon: Icons.event_available_rounded,
      onTap: (c) => c.go(AppRoutes.agenda),
    ),
    _Stat(
      key: 'dashboard_mobile_kpi_quotes',
      label: 'Orçamento',
      value: '${s.pendingQuotes.length}',
      icon: Icons.request_quote_outlined,
      onTap: (c) => c.go(AppRoutes.quotes),
    ),
    _Stat(
      key: 'dashboard_mobile_kpi_revenue',
      label: 'Receita prevista',
      value: QuoteMoneyDisplay.format(s.plannedRevenueCents),
      icon: Icons.trending_up_rounded,
      onTap: (c) => c.go(AppRoutes.financial),
    ),
  ];

  /// Todos os dez indicadores existentes — nenhum é perdido na expansão.
  List<_Stat> _allStats(DashboardOperationsSnapshot s) => [
    ..._summaryStats(s),
    _Stat(
      key: 'dashboard_kpi_contracts_waiting',
      label: 'Contratos aguardando',
      value: '${s.contractsAwaitingSignature.length}',
      icon: Icons.draw_outlined,
      onTap: (c) => c.push(AppRoutes.contracts),
    ),
    _Stat(
      key: 'dashboard_kpi_received_revenue',
      label: 'Receita recebida',
      value: QuoteMoneyDisplay.format(s.receivedRevenueCents),
      icon: Icons.payments_outlined,
      onTap: (c) => c.push(AppRoutes.financial),
    ),
    _Stat(
      key: 'dashboard_kpi_issued_invoices',
      label: 'Faturamentos emitidos',
      value: '${s.issuedInvoices.length}',
      icon: Icons.receipt_long_outlined,
      onTap: (c) => c.push(AppRoutes.invoices),
    ),
    _Stat(
      key: 'dashboard_kpi_team_unavailable',
      label: 'Equipe indisponível',
      value: '${s.unavailableTeamCount}',
      icon: Icons.groups_outlined,
      onTap: (c) => c.push(AppRoutes.team),
    ),
    _Stat(
      key: 'dashboard_kpi_events_week',
      label: 'Compromissos da semana',
      value: '${s.eventsThisWeek.length}',
      icon: Icons.date_range_outlined,
      onTap: (c) => c.push(AppRoutes.agenda),
    ),
    _Stat(
      key: 'dashboard_kpi_equipment_unavailable',
      label: 'Equipamentos indisponíveis',
      value: '${s.unavailableEquipmentCount}',
      icon: Icons.handyman_outlined,
      onTap: (c) => c.push(AppRoutes.equipment),
    ),
    _Stat(
      key: 'dashboard_kpi_vehicles_unavailable',
      label: 'Veículos indisponíveis',
      value: '${s.unavailableVehicleCount}',
      icon: Icons.local_shipping_outlined,
      onTap: (c) => c.push(AppRoutes.vehicles),
    ),
  ];
}

/// Definição de um indicador do painel de resumo/faixa.
class _Stat {
  const _Stat({
    required this.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String key;
  final String label;
  final String value;
  final IconData icon;
  final void Function(BuildContext) onTap;
}

// ─────────────────────────────────────────────────────────────────────────────
// Medidas e cores — tiradas da prancha, não estimadas
// ─────────────────────────────────────────────────────────────────────────────

/// Geometria da prancha oficial, convertida para a escala lógica.
///
/// A área útil da referência (874 × 1568 px de 941 × 1671) foi medida pixel a
/// pixel e dividida por 2,0326 — o fator que faz 874 px da prancha equivalerem
/// aos 430 px lógicos de um iPhone. Daí saem os números abaixo: margem de 22,6,
/// cartão de compromisso de 76 de altura, clima de 153 × 60, resumo de 90,
/// atenção de 62 e a barra de 65. Com os mesmos números em um só lugar, a
/// conferência visual deixa de depender de "ajuste a olho".
class _Plate {
  const _Plate._();

  static const double designWidth = 430;

  /// Margem lateral: medida na prancha em 24,85 px de tinta a 430 (5,8% da
  /// largura). A caixa do texto começa ~0,9 px antes da tinta, daí 24.
  static double hPad(double width) =>
      24.0 * (width / designWidth).clamp(0.90, 1.08);

  /// Folga da prancha no topo: 90 px da imagem (127 − 37) divididos por 2,0326.
  /// No aparelho a área segura é maior e assume o lugar desta folga.
  static const double topSlack = 44;

  /// Folga no fim da composição — a sobra de altura fica AQUI, depois da
  /// última seção, e nunca entre os blocos.
  static const double bottomSlack = 20;

  static const double headerHeight = 44;

  /// Lockup oficial: 42% da largura (181 px a 430).
  static const double logoWidthFraction = 0.42;

  static const double cardRadius = 10;

  /// Clima: 153 × 60 (35,6% da largura).
  static const double weatherWidthFraction = 0.356;
  static const double weatherHeight = 60;

  static const double eventCardHeight = 73.3;
  static const double eventCardGap = 7.3;
  static const double summaryCardHeight = 87.6;
  static const double alertCardHeight = 62;

  /// Intervalos verticais medidos na prancha, na escala 874 → 430 (2,0326).
  ///
  /// São valores FIXOS: a composição não se estica para preencher a tela. O
  /// excedente vertical fica depois da última seção.
  ///
  /// | Intervalo | Prancheta (px) | Lógico |
  /// |---|---|---|
  /// | marca → saudação | 71 | 34,9 (tinta a tinta) |
  /// | saudação → apoio | 13 | 6,5 (tinta a tinta) |
  /// | apoio → "Hoje" | 67 | 32,9 (tinta a tinta) |
  /// | rótulo → cartão | 20 / 25 / 16 | 9,8 / 12,4 / 6,9 (um só: 7) |
  /// | último cartão → "Resumo" | 59 | 29,0 (tinta a tinta) |
  /// | cartão do resumo → "Atenção" | 58 | 28,4 (tinta a tinta) |
  ///
  /// Cada valor foi então conferido na captura 430×932 com a composição da
  /// prancha: o que vale é a TINTA de cada bloco cair onde a prancha manda, e
  /// não a caixa do texto — por isso o número final difere alguns décimos do
  /// cálculo puro (a tinta da Inter começa ~4 px abaixo do topo da caixa).
  ///
  /// As alturas de cartão já descontam o filete de 1 px que o `Ink` soma ao
  /// layout: 75,3 − 2 = 73,3 (compromisso) e 89,6 − 2 = 87,6 (resumo).
  static const double gapBrand = 29.2;
  static const double gapGreeting = 4.9;
  static const double gapToday = 30.0;
  static const double gapHeading = 7;
  static const double gapResumo = 25.8;
  static const double gapAtencao = 27.9;
}

/// Cores medidas na prancha (amostragem direta do PNG oficial).
class _Ink {
  const _Ink._();

  /// Dourado do nome, do ponto/régua e dos ícones: #F1BF61.
  static const Color gold = Color(0xFFF1BF61);

  /// Dourado das ações curtas ("Ver agenda"): mais luminoso que o do nome.
  static const Color goldAction = Color(0xFFF4CE55);

  /// Preenchimento dos cartões de compromisso: #060606.
  static const Color card = Color(0xFF060606);

  /// Filete dos cartões: branco a 8,6% — visível no preto, sem moldura.
  static const Color cardEdge = Color(0x16FFFFFF);

  /// Topo do cartão de resumo: luz quente (#131009) que decai até #070606.
  static const Color summaryTop = Color(0xFF131009);
  static const Color summaryBottom = Color(0xFF070606);
  static const Color summaryEdge = Color(0x22E8C98A);

  /// Tile do ícone de pendência: superfície quente mediana.
  static const Color alertTile = Color(0xFF1C1913);

  static const Color textSoft = Color(0xFF9C9C9C);
}

// ─────────────────────────────────────────────────────────────────────────────
// 1 — Marca oficial
// ─────────────────────────────────────────────────────────────────────────────

/// Cabeçalho do Painel: menu à esquerda e lockup oficial centralizado.
///
/// O arquivo usado é o **lockup completo** (`opper_pro_lockup.png`): ele já traz
/// a engrenagem, o lettering e a assinatura "INTELIGÊNCIA PARA EVENTOS" no
/// desenho original. Nada é recortado, recomposto ou redesenhado — a versão
/// anterior usava só o lettering e remontava a assinatura em texto, o que
/// perdia a engrenagem da referência.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      height: _Plate.headerHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            // A referência entra ~9 px na caixa do conteúdo: o ícone de menu
            // fica em ~33 px e a marca/demais blocos em 24 px.
            child: Padding(
              padding: const EdgeInsets.only(left: 9),
              child: _HeaderAction(
                key: const Key('dashboard_mobile_menu'),
                glyph: Icons.menu_rounded,
                label: 'Abrir menu',
                onTap: () {
                  final shellAction = AppShell.menuActionOf(context);
                  if (shellAction != null) {
                    shellAction();
                    return;
                  }
                  Scaffold.maybeOf(context)?.openDrawer();
                },
              ),
            ),
          ),
          Semantics(
            header: true,
            label: 'OPPER PRO — INTELIGÊNCIA PARA EVENTOS',
            child: Image.asset(
              'assets/branding/opper_pro/opper_pro_lockup.png',
              key: const Key('eventpro_brand_logo_dashboard'),
              width: width * _Plate.logoWidthFraction,
              filterQuality: FilterQuality.high,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// Controle do cabeçalho (menu).
///
/// Executa navegação que JÁ existe: abre a gaveta do shell.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final IconData glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            glyph,
            size: 24,
            color: AppColors.white.withValues(alpha: 0.88),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2 — Saudação e clima
// ─────────────────────────────────────────────────────────────────────────────

class _GreetingBlock extends StatelessWidget {
  const _GreetingBlock({required this.name, required this.date});

  final String name;
  final DateTime date;

  String get _greeting {
    final hour = date.hour;
    if (hour >= 5 && hour < 12) return 'Bom dia';
    if (hour >= 12 && hour < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  /// Primeiro nome da casa, como no Painel ("Marcelo.").
  ///
  /// Só o primeiro termo do nome de exibição entra: a razão social inteira
  /// ("MARCELO PP FESTAS & EVENTOS") estourava a linha e obrigava a reticências.
  /// Enquanto a empresa não estiver configurada, a linha do nome simplesmente
  /// não aparece — nada de texto de sistema virando nome de pessoa.
  String get _firstName {
    final raw = name.trim();
    if (raw.isEmpty) return '';
    final first = raw.split(RegExp(r'\s+')).first;
    if (first.toLowerCase().startsWith('personalize')) return '';
    final lower = first.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    // Painel: saudação em DUAS linhas à esquerda (serifa) e o cartão de clima à
    // direita. O cartão NÃO é um bloco solto: ele tem superfície própria, com o
    // ícone destacado, a temperatura, a condição e a cidade.
    //
    // Entrelinha medida na prancha: a tinta da segunda linha começa 25,1 px
    // lógicos abaixo da primeira (140,7 − 115,6). Os `height` de cada linha são
    // apertados até a caixa encostar na tinta — é o que mantém a folga de ~6 px
    // entre "Boa noite," e o nome (em vez de 12) e o "apoio" na posição certa.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_greeting,',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Playfair Display',
                  fontSize: 27.5,
                  fontWeight: FontWeight.w400,
                  height: 0.83,
                  letterSpacing: -0.2,
                  color: AppColors.white.withValues(alpha: 0.93),
                ),
              ),
              if (_firstName.isNotEmpty)
                Text(
                  '$_firstName.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Playfair Display',
                    fontSize: 42,
                    fontWeight: FontWeight.w700,
                    height: 0.85,
                    letterSpacing: -0.8,
                    color: _Ink.gold,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _WeatherCard(width: width * _Plate.weatherWidthFraction),
      ],
    );
  }
}

/// Frase de apoio em largura inteira, abaixo das duas colunas.
class _SupportLine extends StatelessWidget {
  const _SupportLine();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Tudo pronto para o próximo evento?',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        height: 1.25,
        color: AppColors.white.withValues(alpha: 0.56),
      ),
    );
  }
}

/// Cartão de clima da prancha — temperatura, condição e local, do serviço REAL
/// da Agenda.
///
/// Nada é fabricado: sem leitura, o cartão mantém a mesma moldura e declara a
/// indisponibilidade (`—`), em vez de exibir um número inventado. Tocar abre o
/// seletor de local já existente, que também força a atualização.
class _WeatherCard extends ConsumerWidget {
  const _WeatherCard({required this.width});

  /// Largura FIXA do cartão. Fixar é o que impede a apresentação de depender do
  /// tamanho do nome da empresa: o cartão não encolhe nem empurra a saudação, e
  /// o cabeçalho fica estável em qualquer iPhone.
  final double width;

  static IconData _glyph(AgendaWeatherCondition condition) =>
      switch (condition) {
        AgendaWeatherCondition.clear => Icons.wb_sunny_rounded,
        AgendaWeatherCondition.partlyCloudy => Icons.wb_cloudy_rounded,
        AgendaWeatherCondition.cloudy => Icons.cloud_rounded,
        AgendaWeatherCondition.rain => Icons.grain_rounded,
        AgendaWeatherCondition.storm => Icons.flash_on_rounded,
        AgendaWeatherCondition.snow => Icons.ac_unit_rounded,
        AgendaWeatherCondition.fog => Icons.blur_on_rounded,
        AgendaWeatherCondition.unknown => Icons.wb_cloudy_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(agendaWeatherProvider);
    final snapshot = weather.value?.snapshot;
    final loading = weather.isLoading && !weather.hasValue;

    final hasReading = snapshot != null;
    final semantics = hasReading
        ? '${snapshot.temperatureC} graus, ${snapshot.condition.label}, '
              '${snapshot.locationLabel}. Toque para alterar o local.'
        : 'Clima sem leitura. Toque para escolher o local.';

    return Semantics(
      button: true,
      label: semantics,
      child: GestureDetector(
        key: const Key('dashboard_mobile_weather'),
        onTap: () => showAgendaWeatherLocationDialog(context, ref),
        behavior: HitTestBehavior.opaque,
        child: _WeatherSurface(
          width: width,
          child: hasReading
              ? _WeatherReading(
                  snapshot: snapshot,
                  glyph: _glyph(snapshot.condition),
                )
              : _WeatherPrompt(loading: loading),
        ),
      ),
    );
  }
}

/// Superfície do cartão de clima: a mesma do Painel (preto #060606 com filete
/// de 8,6%), canto de 10 e altura fixa de 60.
class _WeatherSurface extends StatelessWidget {
  const _WeatherSurface({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: _Plate.weatherHeight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: _Ink.card,
        borderRadius: BorderRadius.circular(_Plate.cardRadius),
        border: Border.all(color: _Ink.cardEdge),
      ),
      child: child,
    );
  }
}

/// Leitura disponível: ícone dourado à esquerda; temperatura, condição e cidade
/// empilhadas à direita — a composição do cartão da referência.
class _WeatherReading extends StatelessWidget {
  const _WeatherReading({required this.snapshot, required this.glyph});

  final AgendaWeatherSnapshot snapshot;
  final IconData glyph;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(glyph, size: 28, color: _Ink.gold.withValues(alpha: 0.95)),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${snapshot.temperatureC}°',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                  letterSpacing: -0.8,
                  color: AppColors.white.withValues(alpha: 0.97),
                ),
              ),
              const SizedBox(height: 3),
              // Condição e cidade em uma linha cada: `scaleDown` mantém o texto
              // inteiro (nada de reticências) dentro da largura do cartão.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  snapshot.condition.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0.1,
                    height: 1.1,
                    color: AppColors.white.withValues(alpha: 0.66),
                  ),
                ),
              ),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  snapshot.locationLabel,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 9,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0.1,
                    height: 1.1,
                    color: AppColors.white.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sem leitura: ícone e convite para definir o local, na mesma moldura.
class _WeatherPrompt extends StatelessWidget {
  const _WeatherPrompt({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          loading ? Icons.cloud_queue_rounded : Icons.place_outlined,
          size: 22,
          color: _Ink.gold.withValues(alpha: loading ? 0.45 : 0.9),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            loading ? 'Previsão…' : 'Definir local',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              height: 1.15,
              color: _Ink.gold.withValues(alpha: loading ? 0.55 : 0.95),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Título de seção + ação curta
// ─────────────────────────────────────────────────────────────────────────────

/// Título de seção na linguagem do Painel: **caixa de frase**, 16 px e peso
/// alto. A ação à direita é curta, dourada e termina na seta discreta da
/// prancha ("Ver agenda ›") — sem filete separador.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title, {this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final hasAction = actionLabel != null && onAction != null;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              height: 1.2,
              color: AppColors.white.withValues(alpha: 0.97),
            ),
          ),
        ),
        if (hasAction) ...[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 1),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel!,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.1,
                      color: _Ink.goldAction,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 13,
                    color: _Ink.goldAction,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3 — Hoje (linha de tempo)
// ─────────────────────────────────────────────────────────────────────────────

/// Um cartão por compromisso do dia, na ordem cronológica do serviço.
///
/// Nenhum compromisso é omitido ou substituído: a lista percorre todos os
/// `eventsToday` e o estado vazio só aparece quando não há nenhum.
class _TodayTimeline extends StatelessWidget {
  const _TodayTimeline({required this.events, required this.onOpenAgenda});

  final List<AgendaOccupancy> events;
  final VoidCallback onOpenAgenda;

  /// Hora cheia de parede: "14:00", "02:00".
  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const _Surface(
        key: Key('dashboard_mobile_today_empty'),
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Row(
          children: [
            Icon(
              Icons.event_available_rounded,
              size: 18,
              color: _Ink.gold,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Nenhum compromisso hoje',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  height: 1.25,
                  color: _Ink.textSoft,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      key: const Key('dashboard_mobile_today'),
      children: [
        for (var i = 0; i < events.length; i++) ...[
          if (i > 0) const SizedBox(height: _Plate.eventCardGap),
          _TodayEventCard(event: events[i], onTap: onOpenAgenda),
        ],
      ],
    );
  }
}

/// Cartão de um compromisso do dia, na composição da prancha.
///
/// Colunas medidas na referência (em relação à borda esquerda do cartão):
/// horário em 16; ponto dourado em 75,6; régua vertical em 94,7; conteúdo em
/// 111,2. O horário de início fica branco, o de fim cinza, e o ponto + a régua
/// marcam a passagem do tempo.
class _TodayEventCard extends StatelessWidget {
  const _TodayEventCard({required this.event, required this.onTap});

  final AgendaOccupancy event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final venue = event.venue?.trim();
    final address = event.localAddress?.trim();
    final notes = event.notes?.trim();

    // Terceira linha: o endereço quando existir (dado real do evento) e, na
    // falta dele, a anotação do compromisso. Nunca as duas.
    final thirdLine = (address != null && address.isNotEmpty)
        ? address
        : (notes != null && notes.isNotEmpty ? notes : null);

    return _Surface(
      key: Key('dashboard_mobile_today_event_${event.id}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: _Plate.eventCardHeight,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(width: 16),
              // 1 — HORÁRIOS: mesma coluna, contraste diferente.
              SizedBox(
                width: 56,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TimeText(
                      _TodayTimeline.time(event.start),
                      color: AppColors.white.withValues(alpha: 0.96),
                      weight: FontWeight.w600,
                    ),
                    const SizedBox(height: 2),
                    _TimeText(
                      _TodayTimeline.time(event.end),
                      color: AppColors.white.withValues(alpha: 0.52),
                      weight: FontWeight.w400,
                    ),
                  ],
                ),
              ),
              // 2 — PONTO: marcador dourado centrado na altura do cartão.
              SizedBox(
                width: 7.4,
                child: Center(
                  child: Container(
                    width: 7.4,
                    height: 7.4,
                    decoration: const BoxDecoration(
                      color: _Ink.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 15.5),
              // 3 — RÉGUA: fio dourado de ponta a ponta do conteúdo.
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: SizedBox(
                  width: 1.2,
                  child: ColoredBox(color: Color(0x8CF1BF61)),
                ),
              ),
              const SizedBox(width: 15.3),
              // 4 — CONTEÚDO: título, local e complemento.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 12, 14, 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          letterSpacing: -0.1,
                          color: AppColors.white.withValues(alpha: 0.97),
                        ),
                      ),
                      if (venue != null && venue.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 11,
                              color: AppColors.white.withValues(alpha: 0.55),
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                venue,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w400,
                                  height: 1.2,
                                  color: AppColors.white.withValues(alpha: 0.62),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (thirdLine != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          thirdLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                            height: 1.2,
                            color: AppColors.white.withValues(alpha: 0.42),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horário do cartão: 15 px, tabular, nunca quebrando em duas linhas.
class _TimeText extends StatelessWidget {
  const _TimeText(
    this.value, {
    required this.color,
    required this.weight,
  });

  final String value;
  final Color color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Com a fonte do sistema ampliada, o horário reduz em vez de quebrar: é um
    // dado de leitura rápida e não pode virar duas linhas.
    return SizedBox(
      height: 17 * (scale > 1.15 ? 1.0 : 1.0),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 15,
            fontWeight: weight,
            height: 1.1,
            letterSpacing: -0.2,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4 — Resumo do dia
// ─────────────────────────────────────────────────────────────────────────────

/// Três indicadores em UMA linha, separados por filetes de altura inteira —
/// exatamente a faixa da prancha (valor grande, rótulo pequeno).
///
/// O cartão é mais alto que o conteúdo: na referência o número e o rótulo ficam
/// no terço inferior, com respiro em cima. Isso é geometria, não espaço vazio.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      key: const Key('dashboard_mobile_kpi_card'),
      tone: _SurfaceTone.summary,
      child: SizedBox(
        height: _Plate.summaryCardHeight,
        child: Row(
          key: const Key('dashboard_mobile_kpi_grid'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0)
                Container(width: 1, color: AppColors.white.withValues(alpha: 0.08)),
              Expanded(
                child: InkWell(
                  key: Key(stats[i].key),
                  onTap: () => stats[i].onTap(context),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(17, 0, 10, 13),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // `scaleDown` mantém o valor inteiro ("R$ 38.840,00") em
                        // vez de cortar com reticências.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            stats[i].value,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                              letterSpacing: -0.4,
                              color: AppColors.white.withValues(alpha: 0.97),
                            ),
                          ),
                        ),
                        Text(
                          stats[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w400,
                            height: 1.2,
                            letterSpacing: 0,
                            color: _Ink.textSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Indicadores restantes da expansão — mesmas linhas compactas da prancha,
/// para que nenhum dos dez se perca.
class _ExtraStats extends StatelessWidget {
  const _ExtraStats({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) return const SizedBox.shrink();
    return _Surface(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: AppColors.white.withValues(alpha: 0.05),
              ),
            InkWell(
              key: Key(stats[i].key),
              onTap: () => stats[i].onTap(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Icon(
                      stats[i].icon,
                      size: 15,
                      color: AppColors.white.withValues(alpha: 0.35),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        stats[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: AppColors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      stats[i].value,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Superfícies
// ─────────────────────────────────────────────────────────────────────────────

enum _SurfaceTone {
  /// Compromissos e pendências: preto #060606 com filete claro de 8,6%.
  card,

  /// Resumo: mesma base, com luz quente no topo (é o bloco de destaque).
  summary,
}

/// Superfície do Painel: preto profundo, filete hairline e canto de 10.
class _Surface extends StatelessWidget {
  const _Surface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = EdgeInsets.zero,
    this.tone = _SurfaceTone.card,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final _SurfaceTone tone;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_Plate.cardRadius);
    final decoration = switch (tone) {
      _SurfaceTone.card => BoxDecoration(
        borderRadius: radius,
        color: _Ink.card,
        border: Border.all(color: _Ink.cardEdge),
      ),
      _SurfaceTone.summary => BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: _Ink.summaryEdge),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_Ink.summaryTop, _Ink.summaryBottom],
        ),
      ),
    };

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: _Ink.gold.withValues(alpha: 0.07),
          highlightColor: _Ink.gold.withValues(alpha: 0.04),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 5 — Atenção
// ─────────────────────────────────────────────────────────────────────────────

/// Pendências do dia — o cartão da prancha.
///
/// Ícone em tile quente (o "esquadro" da referência) e o texto do alerta real
/// em primeiro plano: mensagem do snapshot, nem reescrita nem exemplificada.
/// O cartão é tocável e leva à rota que o próprio alerta declara; sem rota, ele
/// continua apenas informativo.
class _AlertsCard extends StatelessWidget {
  const _AlertsCard({super.key, required this.alerts});

  final List<DashboardAlert> alerts;

  static IconData _glyph(DashboardAlertSeverity severity) => switch (severity) {
    DashboardAlertSeverity.info => Icons.info_outline_rounded,
    DashboardAlertSeverity.warning => Icons.warning_amber_rounded,
    DashboardAlertSeverity.error => Icons.error_outline_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final worst = alerts.any((a) => a.severity == DashboardAlertSeverity.error)
        ? DashboardAlertSeverity.error
        : alerts.any((a) => a.severity == DashboardAlertSeverity.warning)
        ? DashboardAlertSeverity.warning
        : DashboardAlertSeverity.info;
    String? route;
    for (final alert in alerts) {
      final candidate = alert.route?.trim();
      if (candidate != null && candidate.isNotEmpty) {
        route = candidate;
        break;
      }
    }

    return _Surface(
      key: const Key('dashboard_alerts_card'),
      onTap: route == null ? null : () => context.go(route!),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: _Plate.alertCardHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 16, 12),
          child: Row(
            children: [
              // Tile do ícone: 38 × 36, superfície quente, canto de 9.
              Container(
                width: 38,
                height: 36,
                decoration: BoxDecoration(
                  color: _Ink.alertTile,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: Icon(
                    _glyph(worst),
                    size: 21,
                    color: AppColors.white.withValues(alpha: 0.92),
                  ),
                ),
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < alerts.length; i++) ...[
                      if (i > 0) const SizedBox(height: 7),
                      Text(
                        alerts[i].message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          letterSpacing: -0.1,
                          color: AppColors.white.withValues(alpha: 0.96),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
