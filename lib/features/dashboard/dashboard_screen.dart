import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import '../quotes/utils/quote_money_display.dart';
import '../settings/providers/company_profile_provider.dart';
import '../settings/utils/company_profile_presenter.dart';
import 'dashboard_modules.dart';
import 'models/dashboard_operations_snapshot.dart';
import 'providers/dashboard_operations_provider.dart';
import 'widgets/dashboard_kpi_card.dart';
import 'widgets/dashboard_section_header.dart';
import 'widgets/dashboard_shortcut_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const _maxContentWidth = 1200.0;
  static const _horizontalPadding = 24.0;
  static const _topPadding = 32.0;
  static const _sectionSpacing = 40.0;
  static const _gridSpacing = 20.0;
  static const _headerToCardsSpacing = 16.0;

  int _columnCountForWidth(double width) {
    if (width >= 900) return 4;
    if (width >= 600) return 2;
    return 1;
  }

  int _kpiColumnCountForWidth(double width) {
    if (width >= 1100) return 4;
    if (width >= 800) return 3;
    if (width >= 560) return 2;
    return 1;
  }

  double _contentWidthFor(double bodyWidth) {
    return (bodyWidth - (_horizontalPadding * 2)).clamp(0, _maxContentWidth);
  }

  double _cardWidthFor(double bodyWidth, int columnCount) {
    final contentWidth = _contentWidthFor(bodyWidth);
    final totalSpacing = _gridSpacing * (columnCount - 1);
    return (contentWidth - totalSpacing) / columnCount;
  }

  void _onModuleTap(BuildContext context, DashboardModuleId id) {
    // Prefer go() for module switches to keep navigation shallow and fluid.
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
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(companyProfileProvider);
    final companyLine = profile == null
        ? 'Personalize sua empresa em Configurações'
        : CompanyProfilePresenter.displayName(profile);
    final operationsAsync = ref.watch(dashboardOperationsProvider);

    return Scaffold(
      appBar: const AppPageHeader(title: 'Visão Geral'),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final moduleColumns = _columnCountForWidth(constraints.maxWidth);
          final kpiColumns = _kpiColumnCountForWidth(constraints.maxWidth);
          return SingleChildScrollView(
            key: const Key('dashboard_operations_scroll'),
            padding: const EdgeInsets.fromLTRB(
              _horizontalPadding,
              _topPadding,
              _horizontalPadding,
              _topPadding,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      label: 'Bem-vindo ao EventPro',
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          Text(
                            'Bem-vindo ao',
                            style: AppTextStyles.headlineMedium,
                          ),
                          Image.asset(
                            'assets/branding/operai/operai_wordmark.png',
                            key: const Key('eventpro_brand_logo_dashboard'),
                            width: 220,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      companyLine,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.mutedWhite,
                      ),
                    ),
                    const SizedBox(height: _sectionSpacing),
                    const DashboardSectionHeader(title: 'Módulos'),
                    const SizedBox(height: _headerToCardsSpacing),
                    Wrap(
                      spacing: _gridSpacing,
                      runSpacing: _gridSpacing,
                      children: [
                        for (final module in dashboardModules)
                          SizedBox(
                            width: _cardWidthFor(
                              constraints.maxWidth,
                              moduleColumns,
                            ),
                            child: DashboardShortcutCard(
                              module: module,
                              onTap: () => _onModuleTap(context, module.id),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: _sectionSpacing),
                    const Divider(height: 1, color: AppColors.border),
                    const SizedBox(height: _sectionSpacing),
                    operationsAsync.when(
                      data: (snapshot) => _OperationsBody(
                        snapshot: snapshot,
                        bodyWidth: constraints.maxWidth,
                        kpiColumns: kpiColumns,
                        cardWidthFor: _cardWidthFor,
                        gridSpacing: _gridSpacing,
                      ),
                      loading: () => _OperationsBody(
                        snapshot: DashboardOperationsSnapshot.empty,
                        bodyWidth: constraints.maxWidth,
                        kpiColumns: kpiColumns,
                        cardWidthFor: _cardWidthFor,
                        gridSpacing: _gridSpacing,
                      ),
                      error: (_, _) => Text(
                        'Não foi possível carregar a visão geral.',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OperationsBody extends StatelessWidget {
  const _OperationsBody({
    required this.snapshot,
    required this.bodyWidth,
    required this.kpiColumns,
    required this.cardWidthFor,
    required this.gridSpacing,
  });

  final DashboardOperationsSnapshot snapshot;
  final double bodyWidth;
  final int kpiColumns;
  final double Function(double bodyWidth, int columnCount) cardWidthFor;
  final double gridSpacing;

  @override
  Widget build(BuildContext context) {
    final kpiWidth = cardWidthFor(bodyWidth, kpiColumns);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DashboardSectionHeader(title: 'Resumo do dia'),
        const SizedBox(height: 12),
        Wrap(
          key: const Key('dashboard_kpi_grid'),
          spacing: gridSpacing,
          runSpacing: gridSpacing,
          children: [
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_events_today'),
                label: 'Compromissos de hoje',
                value: '${snapshot.eventsToday.length}',
                icon: Icons.today_outlined,
                onTap: () => context.push(AppRoutes.agenda),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_events_week'),
                label: 'Compromissos da semana',
                value: '${snapshot.eventsThisWeek.length}',
                icon: Icons.date_range_outlined,
                onTap: () => context.push(AppRoutes.agenda),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_pending_quotes'),
                label: 'Orçamentos pendentes',
                value: '${snapshot.pendingQuotes.length}',
                icon: Icons.request_quote_outlined,
                onTap: () => context.push(AppRoutes.quotes),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_contracts_waiting'),
                label: 'Contratos aguardando assinatura',
                value: '${snapshot.contractsAwaitingSignature.length}',
                icon: Icons.draw_outlined,
                onTap: () => context.push(AppRoutes.contracts),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_issued_invoices'),
                label: 'Faturamentos emitidos',
                value: '${snapshot.issuedInvoices.length}',
                icon: Icons.receipt_long_outlined,
                onTap: () => context.push(AppRoutes.invoices),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_planned_revenue'),
                label: 'Receita prevista',
                value: QuoteMoneyDisplay.format(snapshot.plannedRevenueCents),
                icon: Icons.trending_up,
                onTap: () => context.push(AppRoutes.invoices),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_received_revenue'),
                label: 'Receita recebida',
                value: QuoteMoneyDisplay.format(snapshot.receivedRevenueCents),
                icon: Icons.payments_outlined,
                onTap: () => context.push(AppRoutes.financial),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_equipment_unavailable'),
                label: 'Equipamentos indisponíveis',
                value: '${snapshot.unavailableEquipmentCount}',
                icon: Icons.handyman_outlined,
                onTap: () => context.push(AppRoutes.equipment),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_team_unavailable'),
                label: 'Equipe indisponível',
                value: '${snapshot.unavailableTeamCount}',
                icon: Icons.groups_outlined,
                onTap: () => context.push(AppRoutes.team),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_vehicles_unavailable'),
                label: 'Veículos indisponíveis',
                value: '${snapshot.unavailableVehicleCount}',
                icon: Icons.local_shipping_outlined,
                onTap: () => context.push(AppRoutes.vehicles),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
