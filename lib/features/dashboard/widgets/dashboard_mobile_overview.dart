import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../agenda/models/agenda_occupancy.dart';
import '../../agenda/utils/agenda_occupancy_presenter.dart';
import '../../quotes/utils/quote_money_display.dart';
import '../dashboard_modules.dart';
import '../models/dashboard_alert.dart';
import '../models/dashboard_operations_snapshot.dart';
import 'dashboard_overview_panels.dart';

/// Visão Geral — composição MOBILE (iPhone / Android).
///
/// A composição aprovada para desktop colapsa em 1 coluna abaixo de 520 px:
/// empilhava 22 cards e levava a agenda de hoje para a 1,77ª tela. Esta
/// composição reordena a MESMA informação por prioridade de uso e trata o
/// mobile como produto próprio, não como desktop espremido.
///
/// Disciplina visual:
///   • UM protagonista — o cartão "Hoje".
///   • Dourado só onde carrega significado (ação, dado do dia, marca).
///   • Cabeçalhos de seção em branco esmaecido, não em ouro.
///   • Superfícies diferenciadas por camada, não todas iguais.
///
/// Somente apresentação: nenhum provider, consulta, cálculo, rota ou regra de
/// negócio é criado, alterado ou removido. Todos os módulos seguem acessíveis.
class DashboardMobileOverview extends StatefulWidget {
  const DashboardMobileOverview({
    super.key,
    required this.snapshot,
    required this.companyLine,
    required this.brandLockup,
  });

  final DashboardOperationsSnapshot snapshot;
  final String companyLine;
  final Widget brandLockup;

  /// Limite abaixo do qual a composição mobile é usada.
  static const double breakpoint = 700.0;

  @override
  State<DashboardMobileOverview> createState() =>
      _DashboardMobileOverviewState();
}

class _DashboardMobileOverviewState extends State<DashboardMobileOverview> {
  bool _showAllKpis = false;
  bool _showAllModules = false;

  static const _moduleColumns = 3;
  static const _hPad = 18.0;

  /// Módulos visíveis com o índice recolhido: 2 linhas de 3 já dão acesso
  /// direto às áreas de uso diário sem empurrar o conteúdo para baixo.
  static final List<DashboardModule> _primaryModules =
      dashboardModules.take(6).toList(growable: false);

  /// Próximo compromisso, excluindo o que já aparece em "Hoje" — evita mostrar
  /// o mesmo evento duas vezes. A ordem vem do snapshot; nada é recalculado.

  AgendaOccupancy? _nextEvent(DashboardOperationsSnapshot s) {
    final todayIds = {for (final e in s.eventsToday) e.id};
    for (final event in s.upcomingEvents) {
      if (!todayIds.contains(event.id)) return event;
    }
    return null;
  }

  void _onModuleTap(BuildContext context, DashboardModuleId id) {
    switch (id) {
      case DashboardModuleId.clients:
        context.go(AppRoutes.clients);
      case DashboardModuleId.catalog:
        context.go(AppRoutes.catalog);
      case DashboardModuleId.quotes:
        context.go(AppRoutes.quotes);
      case DashboardModuleId.agenda:
        context.go(AppRoutes.agenda);
      case DashboardModuleId.financial:
        context.go(AppRoutes.financial);
      case DashboardModuleId.equipment:
        context.go(AppRoutes.equipment);
      case DashboardModuleId.team:
        context.go(AppRoutes.team);
      case DashboardModuleId.operations:
        context.go(AppRoutes.operationsLots);
      case DashboardModuleId.logistics:
        context.go(AppRoutes.vehicles);
      case DashboardModuleId.visualPreview:
        context.go(AppRoutes.visualPreview);
      case DashboardModuleId.contracts:
        context.go(AppRoutes.contracts);
      case DashboardModuleId.settings:
        context.go(AppRoutes.settings);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final next = _nextEvent(s);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    final visibleStats = _showAllKpis ? _allStats(s) : _essentialStats(s);

    return ListView(
      key: const Key('dashboard_mobile_scroll'),
      padding: EdgeInsets.fromLTRB(_hPad, 14, _hPad, 28 + bottomInset),
      children: [
        // ── Marca + data: moldura editorial, sem competir com o conteúdo ──
        _BrandBar(companyLine: widget.companyLine, lockup: widget.brandLockup),
        const SizedBox(height: 26),

        // ── 1. PROTAGONISTA: o dia de hoje ──
        _SectionLabel('Hoje', primary: true),
        const SizedBox(height: 10),
        _TodayHero(
          events: s.eventsToday,
          date: DateTime.now(),
          onOpenAgenda: () => context.go(AppRoutes.agenda),
        ),

        // ── 2. Alertas: só quando há algo a sinalizar ──
        if (s.alerts.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionLabel('Atenção'),
          const SizedBox(height: 10),
          _AlertsCard(alerts: s.alerts),
        ],

        // ── 3. Próximo compromisso: discreto, é contexto não urgência ──
        const SizedBox(height: 22),
        const _SectionLabel('Próximo'),
        const SizedBox(height: 10),
        _NextRow(event: next),

        // ── 4. Resumo: painel de controle (3 linhas + expansão) ──
        const SizedBox(height: 22),
        _SectionLabel(
          'Resumo do dia',
          actionLabel: _showAllKpis ? 'Ocultar' : 'Ver todos (10)',
          onAction: () => setState(() => _showAllKpis = !_showAllKpis),
        ),
        const SizedBox(height: 10),
        _StatsPanel(stats: visibleStats),

        // ── 5. Módulos: navegação direta, sem atalhos duplicados ──
        const SizedBox(height: 22),
        _SectionLabel(
          'Módulos',
          actionLabel: _showAllModules ? 'Recolher' : 'Ver todos (12)',
          onAction: () => setState(() => _showAllModules = !_showAllModules),
        ),
        const SizedBox(height: 10),
        Wrap(
          key: const Key('dashboard_mobile_module_grid'),
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final module
                in _showAllModules ? dashboardModules : _primaryModules)
              SizedBox(
                width:
                    (MediaQuery.sizeOf(context).width -
                        (_hPad * 2) -
                        (10 * (_moduleColumns - 1))) /
                    _moduleColumns,
                child: _ModuleTile(
                  module: module,
                  onTap: () => _onModuleTap(context, module.id),
                ),
              ),
          ],
        ),

        // ── 7. Atividades: por último, como manda a prioridade ──
        const SizedBox(height: 26),
        DashboardActivityPanel(items: s.recentActivities),
      ],
    );
  }

  List<_Stat> _essentialStats(DashboardOperationsSnapshot s) => [
    _Stat(
      key: 'dashboard_kpi_pending_quotes',
      label: 'Orçamentos pendentes',
      value: '${s.pendingQuotes.length}',
      icon: Icons.request_quote_outlined,
      onTap: (c) => c.push(AppRoutes.quotes),
    ),
    _Stat(
      key: 'dashboard_kpi_contracts_waiting',
      label: 'Contratos aguardando',
      value: '${s.contractsAwaitingSignature.length}',
      icon: Icons.draw_outlined,
      onTap: (c) => c.push(AppRoutes.contracts),
    ),
    _Stat(
      key: 'dashboard_kpi_issued_invoices',
      label: 'Faturamentos emitidos',
      value: '${s.issuedInvoices.length}',
      icon: Icons.receipt_long_outlined,
      onTap: (c) => c.push(AppRoutes.invoices),
    ),
  ];

  List<_Stat> _allStats(DashboardOperationsSnapshot s) => [
    ..._essentialStats(s),
    _Stat(
      key: 'dashboard_kpi_events_today',
      label: 'Compromissos de hoje',
      value: '${s.eventsToday.length}',
      icon: Icons.today_outlined,
      onTap: (c) => c.push(AppRoutes.agenda),
    ),
    _Stat(
      key: 'dashboard_kpi_events_week',
      label: 'Compromissos da semana',
      value: '${s.eventsThisWeek.length}',
      icon: Icons.date_range_outlined,
      onTap: (c) => c.push(AppRoutes.agenda),
    ),
    _Stat(
      key: 'dashboard_kpi_planned_revenue',
      label: 'Receita prevista',
      value: QuoteMoneyDisplay.format(s.plannedRevenueCents),
      icon: Icons.trending_up,
      onTap: (c) => c.push(AppRoutes.invoices),
    ),
    _Stat(
      key: 'dashboard_kpi_received_revenue',
      label: 'Receita recebida',
      value: QuoteMoneyDisplay.format(s.receivedRevenueCents),
      icon: Icons.payments_outlined,
      onTap: (c) => c.push(AppRoutes.financial),
    ),
    _Stat(
      key: 'dashboard_kpi_equipment_unavailable',
      label: 'Equipamentos indisponíveis',
      value: '${s.unavailableEquipmentCount}',
      icon: Icons.handyman_outlined,
      onTap: (c) => c.push(AppRoutes.equipment),
    ),
    _Stat(
      key: 'dashboard_kpi_team_unavailable',
      label: 'Equipe indisponível',
      value: '${s.unavailableTeamCount}',
      icon: Icons.groups_outlined,
      onTap: (c) => c.push(AppRoutes.team),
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

/// Definição de uma linha do painel de resumo.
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
// Estrutura
// ─────────────────────────────────────────────────────────────────────────────

/// Cabeçalho de seção mobile.
///
/// Ao contrário do desktop, o rótulo NÃO é dourado: usa branco esmaecido, para
/// que o ouro fique reservado a ações e dados. `primary` marca a única seção
/// com peso de protagonista ("Hoje").
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(
    this.title, {
    this.primary = false,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final bool primary;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title.toUpperCase(),
          style: AppTextStyles.caption.copyWith(
            fontSize: primary ? 11.5 : 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: primary ? 2.8 : 2.2,
            color: primary
                ? AppColors.primary
                : AppColors.white.withValues(alpha: 0.42),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            height: 1,
            color: primary
                ? AppColors.primary.withValues(alpha: 0.22)
                : AppColors.white.withValues(alpha: 0.07),
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onAction,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Text(
                actionLabel!,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: AppColors.primary.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Marca oficial + linha de data do dia.
class _BrandBar extends StatelessWidget {
  const _BrandBar({required this.companyLine, required this.lockup});

  final String companyLine;
  final Widget lockup;

  static const _weekdays = [
    'SEGUNDA',
    'TERÇA',
    'QUARTA',
    'QUINTA',
    'SEXTA',
    'SÁBADO',
    'DOMINGO',
  ];
  static const _months = [
    'JANEIRO',
    'FEVEREIRO',
    'MARÇO',
    'ABRIL',
    'MAIO',
    'JUNHO',
    'JULHO',
    'AGOSTO',
    'SETEMBRO',
    'OUTUBRO',
    'NOVEMBRO',
    'DEZEMBRO',
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateLine =
        '${_weekdays[now.weekday - 1]}, ${now.day} DE ${_months[now.month - 1]}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 42,
          child: Align(alignment: Alignment.centerLeft, child: lockup),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    companyLine.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.4,
                      color: AppColors.primary.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    dateLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.6,
                      color: AppColors.white.withValues(alpha: 0.34),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Superfícies
// ─────────────────────────────────────────────────────────────────────────────

/// Superfície padrão do mobile: grafite quente com filete sutil.
class _Surface extends StatelessWidget {
  const _Surface({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.highlighted = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  /// O protagonista usa filete dourado e brilho; o resto usa branco esmaecido.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: highlighted
                ? AppColors.primary.withValues(alpha: 0.30)
                : AppColors.white.withValues(alpha: 0.06),
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: highlighted
                ? const [Color(0xFF241F16), Color(0xFF151412)]
                : const [Color(0xFF1A1917), Color(0xFF141414)],
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: AppColors.primary.withValues(alpha: 0.07),
          highlightColor: AppColors.primary.withValues(alpha: 0.04),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Selo de dia (dd + mês abreviado) usado no "Próximo".
class _DayBadge extends StatelessWidget {
  const _DayBadge({required this.date});

  final DateTime date;
  static const double _size = 46;

  static const _months = [
    'JAN', 'FEV', 'MAR', 'ABR', 'MAI', 'JUN',
    'JUL', 'AGO', 'SET', 'OUT', 'NOV', 'DEZ',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: AppColors.white.withValues(alpha: 0.04),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            date.day.toString().padLeft(2, '0'),
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: _size * 0.36,
              fontWeight: FontWeight.w700,
              height: 1,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _months[date.month - 1],
            style: AppTextStyles.caption.copyWith(
              fontSize: 8,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              height: 1,
              color: AppColors.white.withValues(alpha: 0.45),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Protagonista
// ─────────────────────────────────────────────────────────────────────────────

/// Cartão "Hoje": o elemento de maior peso da tela.
///
/// Quando há compromisso, a hora é o maior número da tela e o título vem logo
/// abaixo, com filete dourado à esquerda. Quando não há, o vazio é resolvido
/// com elegância (não com um card vazio genérico).
class _TodayHero extends StatelessWidget {
  const _TodayHero({
    required this.events,
    required this.date,
    required this.onOpenAgenda,
  });

  final List<AgendaOccupancy> events;
  final DateTime date;
  final VoidCallback onOpenAgenda;

  static String _time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return _Surface(
        key: const Key('dashboard_mobile_today_empty'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(
                Icons.check_rounded,
                size: 17,
                color: AppColors.primary.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dia livre',
                    style: AppTextStyles.titleSmall.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Nenhum compromisso hoje',
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.white.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return _Surface(
      key: const Key('dashboard_mobile_today'),
      highlighted: true,
      onTap: onOpenAgenda,
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Filete dourado: marca o protagonista sem gritar.
            Container(
              width: 3,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withValues(alpha: 0.05),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < events.length; i++) ...[
                      if (i > 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          child: Container(
                            height: 1,
                            color: AppColors.white.withValues(alpha: 0.07),
                          ),
                        ),
                      _HeroEvent(event: events[i], first: i == 0),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          'Ver agenda do dia',
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 13,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroEvent extends StatelessWidget {
  const _HeroEvent({required this.event, required this.first});

  final AgendaOccupancy event;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final venue = event.venue?.trim();
    final range = AgendaDateFormatter.formatRange(event.start, event.end);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              _TodayHero._time(event.start),
              style: AppTextStyles.titleMedium.copyWith(
                fontSize: first ? 26 : 19,
                fontWeight: FontWeight.w300,
                letterSpacing: -0.5,
                height: 1,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppColors.primary.withValues(alpha: 0.10),
              ),
              child: Text(
                _kindLabel(event.kind),
                style: AppTextStyles.caption.copyWith(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: AppColors.primary.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          event.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.titleSmall.copyWith(
            fontSize: first ? 16.5 : 14.5,
            fontWeight: FontWeight.w600,
            height: 1.3,
            letterSpacing: 0.1,
          ),
        ),
        if ((venue != null && venue.isNotEmpty) || range.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            [if (venue != null && venue.isNotEmpty) venue, range].join('  ·  '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              fontSize: 11.5,
              color: AppColors.white.withValues(alpha: 0.5),
            ),
          ),
        ],
      ],
    );
  }

  static String _kindLabel(AgendaOccupancyKind kind) => switch (kind) {
    AgendaOccupancyKind.proposal => 'PROPOSTA',
    AgendaOccupancyKind.confirmed => 'CONFIRMADO',
    AgendaOccupancyKind.event => 'EVENTO',
    AgendaOccupancyKind.block => 'BLOQUEIO',
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// Próximo
// ─────────────────────────────────────────────────────────────────────────────

class _NextRow extends StatelessWidget {
  const _NextRow({required this.event});

  final AgendaOccupancy? event;

  @override
  Widget build(BuildContext context) {
    final item = event;
    if (item == null) {
      return _Surface(
        key: const Key('dashboard_mobile_next_empty'),
        child: Text(
          'Nenhum evento confirmado à frente',
          style: AppTextStyles.caption.copyWith(
            fontSize: 12,
            color: AppColors.white.withValues(alpha: 0.45),
          ),
        ),
      );
    }

    return _Surface(
      key: const Key('dashboard_mobile_next'),
      onTap: () {
        final quoteId = item.sourceQuoteId;
        if (quoteId != null && quoteId.isNotEmpty) {
          context.push(AppRoutes.quotesDetail(quoteId));
          return;
        }
        final blockId = item.sourceBlockId;
        if (blockId != null && blockId.isNotEmpty) {
          context.push(AppRoutes.agendaDetail(blockId));
        }
      },
      child: Row(
        children: [
          _DayBadge(date: item.start),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  AgendaDateFormatter.formatRange(item.start, item.end),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.white.withValues(alpha: 0.45),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: AppColors.white.withValues(alpha: 0.22),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Resumo
// ─────────────────────────────────────────────────────────────────────────────

/// Painel de controle: linhas rótulo → valor, em vez de cartões soltos.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < stats.length; i++)
            InkWell(
              key: Key(stats[i].key),
              onTap: () => stats[i].onTap(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : Border(
                          top: BorderSide(
                            color: AppColors.white.withValues(alpha: 0.05),
                          ),
                        ),
                ),
                child: Row(
                  children: [
                    Icon(
                      stats[i].icon,
                      size: 15,
                      color: AppColors.white.withValues(alpha: 0.34),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        stats[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.white.withValues(alpha: 0.66),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      stats[i].value,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.white.withValues(alpha: 0.18),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Alertas
// ─────────────────────────────────────────────────────────────────────────────

class _AlertsCard extends StatelessWidget {
  const _AlertsCard({required this.alerts});

  final List<DashboardAlert> alerts;

  @override
  Widget build(BuildContext context) {
    return _Surface(
      key: const Key('dashboard_alerts_card'),
      child: Column(
        children: [
          for (var i = 0; i < alerts.length; i++) ...[
            if (i > 0) const SizedBox(height: 11),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    switch (alerts[i].severity) {
                      DashboardAlertSeverity.info => Icons.info_outline_rounded,
                      DashboardAlertSeverity.warning =>
                        Icons.warning_amber_rounded,
                      DashboardAlertSeverity.error => Icons.error_outline_rounded,
                    },
                    size: 15,
                    color: switch (alerts[i].severity) {
                      DashboardAlertSeverity.info => AppColors.primary,
                      DashboardAlertSeverity.warning => AppColors.warning,
                      DashboardAlertSeverity.error => AppColors.error,
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    alerts[i].message,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      height: 1.4,
                      color: AppColors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Módulos
// ─────────────────────────────────────────────────────────────────────────────

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({required this.module, required this.onTap});

  final DashboardModule module;
  final VoidCallback onTap;

  Color get _accent => switch (module.id) {
    DashboardModuleId.clients => const Color(0xFF6FA8DC),
    DashboardModuleId.catalog => const Color(0xFFD7A84A),
    DashboardModuleId.quotes => const Color(0xFFE0B84F),
    DashboardModuleId.agenda => const Color(0xFF7E9FD4),
    DashboardModuleId.financial => const Color(0xFF5DBB8A),
    DashboardModuleId.equipment => const Color(0xFFC9925B),
    DashboardModuleId.team => const Color(0xFF9B82C4),
    DashboardModuleId.operations => const Color(0xFFD4AF37),
    DashboardModuleId.logistics => const Color(0xFF4FA6A6),
    DashboardModuleId.visualPreview => const Color(0xFFD4AF37),
    DashboardModuleId.contracts => const Color(0xFFB58BC3),
    DashboardModuleId.settings => const Color(0xFFA7A7B3),
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${module.title}. ${module.description}',
      child: _Surface(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: _accent.withValues(alpha: 0.10),
              ),
              child: AppIcon(module.glyph, size: 17, color: _accent),
            ),
            const SizedBox(height: 8),
            Text(
              module.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
