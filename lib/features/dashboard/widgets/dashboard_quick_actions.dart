import 'package:flutter/material.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Atalho rápido da Visão Geral.
///
/// Cada atalho aponta para uma rota de criação que JÁ existe no aplicativo.
/// Nenhuma funcionalidade nova é criada aqui: o toque apenas abre o fluxo
/// oficial do módulo correspondente.
class DashboardQuickAction {
  const DashboardQuickAction({
    required this.label,
    required this.icon,
    required this.route,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final String route;
  final bool primary;
}

const List<DashboardQuickAction> dashboardQuickActions = [
  DashboardQuickAction(
    label: 'Novo Orçamento',
    icon: Icons.request_quote_outlined,
    route: AppRoutes.quotesNew,
    primary: true,
  ),
  DashboardQuickAction(
    label: 'Novo Cliente',
    icon: Icons.person_add_alt_1_outlined,
    route: AppRoutes.clientsNew,
  ),
  DashboardQuickAction(
    label: 'Novo Evento',
    icon: Icons.event_available_outlined,
    route: AppRoutes.agendaNew,
  ),
  DashboardQuickAction(
    label: 'Adicionar Equipamento',
    icon: Icons.inventory_2_outlined,
    route: AppRoutes.equipmentNew,
  ),
  DashboardQuickAction(
    label: 'Ver Agenda',
    icon: Icons.calendar_month_outlined,
    route: AppRoutes.agenda,
  ),
];

/// Faixa de atalhos rápidos da Visão Geral.
class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({super.key, required this.onActionTap});

  final void Function(DashboardQuickAction action) onActionTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Referência aprovada: os 5 atalhos em UMA linha, ocupando a largura
        // útil disponível. Abaixo do breakpoint, quebram em 2/1 colunas
        // (adaptação técnica de responsividade, sem mudar o desenho).
        const gap = 12.0;
        if (constraints.maxWidth >= 760) {
          return Row(
            key: const Key('dashboard_quick_actions'),
            children: [
              for (var i = 0; i < dashboardQuickActions.length; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(
                  child: _QuickActionPill(
                    action: dashboardQuickActions[i],
                    onTap: () => onActionTap(dashboardQuickActions[i]),
                  ),
                ),
              ],
            ],
          );
        }

        final columns = constraints.maxWidth >= 340 ? 2 : 1;
        final itemWidth =
            (constraints.maxWidth - (gap * (columns - 1))) / columns;
        return Wrap(
          key: const Key('dashboard_quick_actions'),
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final action in dashboardQuickActions)
              SizedBox(
                width: itemWidth,
                child: _QuickActionPill(
                  action: action,
                  onTap: () => onActionTap(action),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({required this.action, required this.onTap});

  final DashboardQuickAction action;
  final VoidCallback onTap;

  static const _radius = 12.0;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(_radius);
    final isPrimary = action.primary;
    final foreground = isPrimary ? AppColors.background : AppColors.white;

    return Semantics(
      button: true,
      label: action.label,
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(
              color: isPrimary
                  ? AppColors.primary
                  : AppColors.primary.withValues(alpha: 0.22),
            ),
            gradient: isPrimary
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE6C766), AppColors.primary],
                  )
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1F1D17), Color(0xFF171717)],
                  ),
          ),
          child: InkWell(
            onTap: onTap,
            hoverColor: isPrimary
                ? AppColors.white.withValues(alpha: 0.10)
                : AppColors.primary.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    action.icon,
                    size: 17,
                    color: isPrimary ? AppColors.background : AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      action.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                        color: isPrimary
                            ? foreground
                            : AppColors.white.withValues(alpha: 0.86),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
