import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/registration_date_formatter.dart';
import '../../agenda/models/agenda_occupancy.dart';
import '../../agenda/utils/agenda_occupancy_presenter.dart';
import '../models/dashboard_activity_item.dart';

/// Painel "Próximos compromissos" da Visão Geral.
///
/// Alimentado exclusivamente por [DashboardOperationsSnapshot.upcomingEvents]
/// (dados reais da Agenda). Sem nenhum item, mostra estado vazio — nunca dados
/// demonstrativos.
class DashboardUpcomingPanel extends StatelessWidget {
  const DashboardUpcomingPanel({
    super.key,
    required this.items,
    this.onSeeAgenda,
  });

  final List<AgendaOccupancy> items;
  final VoidCallback? onSeeAgenda;

  static const _maxItems = 4;

  @override
  Widget build(BuildContext context) {
    final visible = items.take(_maxItems).toList(growable: false);
    return _DashboardPanelShell(
      key: const Key('dashboard_upcoming_panel'),
      title: 'Próximos compromissos',
      actionLabel: onSeeAgenda == null ? null : 'Ver agenda',
      onAction: onSeeAgenda,
      child: visible.isEmpty
          ? const _PanelEmptyState(
              icon: Icons.event_available_outlined,
              title: 'Nenhum compromisso agendado',
              message: 'Os próximos eventos da agenda aparecerão aqui.',
            )
          : Column(
              children: [
                for (var index = 0; index < visible.length; index++) ...[
                  if (index > 0)
                    Divider(
                      height: 1,
                      color: AppColors.white.withValues(alpha: 0.05),
                    ),
                  _UpcomingRow(item: visible[index]),
                ],
              ],
            ),
    );
  }
}

/// Painel "Últimas atividades" da Visão Geral.
///
/// Alimentado exclusivamente por
/// [DashboardOperationsSnapshot.recentActivities] — contratos, faturamentos e
/// orçamentos já existentes. Sem nenhum item, mostra estado vazio.
class DashboardActivityPanel extends StatelessWidget {
  const DashboardActivityPanel({super.key, required this.items});

  final List<DashboardActivityItem> items;

  static const _maxItems = 4;

  @override
  Widget build(BuildContext context) {
    final visible = items.take(_maxItems).toList(growable: false);
    return _DashboardPanelShell(
      key: const Key('dashboard_activity_panel'),
      title: 'Últimas atividades',
      child: visible.isEmpty
          ? const _PanelEmptyState(
              icon: Icons.history_outlined,
              title: 'Nenhuma atividade recente',
              message:
                  'Contratos, faturamentos e orçamentos atualizados '
                  'aparecerão aqui.',
            )
          : Column(
              children: [
                for (var index = 0; index < visible.length; index++) ...[
                  if (index > 0)
                    Divider(
                      height: 1,
                      color: AppColors.white.withValues(alpha: 0.05),
                    ),
                  _ActivityRow(item: visible[index]),
                ],
              ],
            ),
    );
  }
}

class _DashboardPanelShell extends StatelessWidget {
  const _DashboardPanelShell({
    super.key,
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.06)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C1A15), Color(0xFF151515)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.6,
                    color: AppColors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    actionLabel!,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PanelEmptyState extends StatelessWidget {
  const _PanelEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 214,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 26,
                color: AppColors.primary.withValues(alpha: 0.55),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTextStyles.titleSmall.copyWith(
                  fontSize: 13.5,
                  color: AppColors.white.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 11.5,
                  color: AppColors.white.withValues(alpha: 0.42),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.item});

  final AgendaOccupancy item;

  static const _monthNames = [
    'JAN',
    'FEV',
    'MAR',
    'ABR',
    'MAI',
    'JUN',
    'JUL',
    'AGO',
    'SET',
    'OUT',
    'NOV',
    'DEZ',
  ];

  VoidCallback? _target(BuildContext context) {
    final quoteId = item.sourceQuoteId;
    if (quoteId != null && quoteId.isNotEmpty) {
      return () => context.push(AppRoutes.quotesDetail(quoteId));
    }
    final blockId = item.sourceBlockId;
    if (blockId != null && blockId.isNotEmpty) {
      return () => context.push(AppRoutes.agendaDetail(blockId));
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final venue = item.venue?.trim();
    final subtitle = [
      AgendaDateFormatter.formatRange(item.start, item.end),
      if (venue != null && venue.isNotEmpty) venue,
    ].join(' · ');

    return InkWell(
      onTap: _target(context),
      borderRadius: BorderRadius.circular(12),
      hoverColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppColors.primary.withValues(alpha: 0.10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.20),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.start.day.toString().padLeft(2, '0'),
                    style: AppTextStyles.titleSmall.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  Text(
                    _monthNames[item.start.month - 1],
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: AppColors.primary.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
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
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.white.withValues(alpha: 0.48),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: item.kind.color.withValues(alpha: 0.12),
                border: Border.all(
                  color: item.kind.color.withValues(alpha: 0.28),
                ),
              ),
              child: Text(
                item.kind.label,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: item.kind.color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.item});

  final DashboardActivityItem item;

  IconData get _icon => switch (item.kind) {
    DashboardActivityKind.contract => Icons.description_outlined,
    DashboardActivityKind.invoice => Icons.receipt_long_outlined,
    DashboardActivityKind.quote => Icons.request_quote_outlined,
    DashboardActivityKind.agenda => Icons.event_note_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final route = item.route;
    final onTap = route == null ? null : () => context.push(route);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      hoverColor: AppColors.primary.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: AppColors.white.withValues(alpha: 0.05),
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Icon(
                _icon,
                size: 16,
                color: AppColors.white.withValues(alpha: 0.72),
              ),
            ),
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
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.white.withValues(alpha: 0.48),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              RegistrationDateFormatter.format(item.occurredAt),
              style: AppTextStyles.caption.copyWith(
                fontSize: 10.5,
                color: AppColors.white.withValues(alpha: 0.35),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
