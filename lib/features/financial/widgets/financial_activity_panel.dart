import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_activity_item.dart';
import 'financial_palette.dart';

/// "Últimas atividades" side panel.
///
/// Every row is derived from a persisted financial entry (registered, settled
/// or reversed) — see `FinancialActivityBuilder`. When there is nothing real to
/// show, the panel states that instead of filling itself with placeholders.
class FinancialActivityPanel extends StatelessWidget {
  const FinancialActivityPanel({
    super.key,
    required this.items,
    this.onActivityTap,
  });

  final List<FinancialActivityItem> items;
  final ValueChanged<FinancialActivityItem>? onActivityTap;

  static const int _maxItems = 4;

  @override
  Widget build(BuildContext context) {
    final visible = items.take(_maxItems).toList(growable: false);

    return Container(
      key: const Key('financial_activity_panel'),
      decoration: BoxDecoration(
        color: FinancialPalette.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FinancialPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: _PanelTitle(),
          ),
          if (visible.isEmpty)
            const _ActivityEmptyState()
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 12, 10),
              child: Column(
                children: [
                  for (var i = 0; i < visible.length; i++)
                    _ActivityRow(
                      item: visible[i],
                      onTap: onActivityTap == null
                          ? null
                          : () => onActivityTap!(visible[i]),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 13,
          decoration: BoxDecoration(
            color: FinancialPalette.gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'ÚLTIMAS ATIVIDADES',
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.gold,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.item, required this.onTap});

  final FinancialActivityItem item;
  final VoidCallback? onTap;

  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(item.kind);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(_iconFor(item.kind), size: 13, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: FinancialPalette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      item.subtitle,
                      style: AppTextStyles.caption.copyWith(
                        color: FinancialPalette.textSecondary,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _timestamp(item.occurredAt),
                      style: AppTextStyles.caption.copyWith(
                        color: FinancialPalette.textTertiary,
                        fontSize: 10,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _colorFor(FinancialActivityKind kind) => switch (kind) {
    FinancialActivityKind.registered => FinancialPalette.gold,
    FinancialActivityKind.settled => FinancialPalette.income,
    FinancialActivityKind.reversed => FinancialPalette.neutral,
  };

  static IconData _iconFor(FinancialActivityKind kind) => switch (kind) {
    FinancialActivityKind.registered => Icons.add_circle_outline,
    FinancialActivityKind.settled => Icons.check_circle_outline,
    FinancialActivityKind.reversed => Icons.undo_rounded,
  };

  static String _timestamp(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = _months[date.month - 1];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} $hour:$minute';
  }
}

class _ActivityEmptyState extends StatelessWidget {
  const _ActivityEmptyState();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_outlined,
                size: 26,
                color: FinancialPalette.gold.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 10),
              Text(
                'Nenhuma atividade financeira',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  color: FinancialPalette.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Lançamentos e quitações aparecerão aqui.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  color: FinancialPalette.textTertiary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
