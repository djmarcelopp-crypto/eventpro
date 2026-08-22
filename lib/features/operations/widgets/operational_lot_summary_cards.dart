import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/operational_lot_summary.dart';

/// Summary cards of the LOTES OPERACIONAIS screen, mirroring the Estoque
/// pattern: compact cards with the real counts from
/// [OperationalLotSummary] (never invented).
class OperationalLotSummaryCards extends StatelessWidget {
  const OperationalLotSummaryCards({super.key, required this.summary});

  final OperationalLotSummary summary;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _SummaryCard(
        key: const Key('operational_lots_summary_planned'),
        label: 'Planejados',
        value: '${summary.planned}',
        glyph: AppIconGlyph.agenda,
        color: AppColors.secondaryText,
      ),
      _SummaryCard(
        key: const Key('operational_lots_summary_preparing'),
        label: 'Em preparação',
        value: '${summary.preparing}',
        glyph: AppIconGlyph.stack,
        color: AppColors.warning,
      ),
      _SummaryCard(
        key: const Key('operational_lots_summary_ready'),
        label: 'Prontos',
        value: '${summary.ready}',
        glyph: AppIconGlyph.checkSeal,
        color: AppColors.primary,
      ),
      _SummaryCard(
        key: const Key('operational_lots_summary_in_operation'),
        label: 'Em operação',
        value: '${summary.inOperation}',
        glyph: AppIconGlyph.operations,
        color: AppColors.success,
      ),
      _SummaryCard(
        key: const Key('operational_lots_summary_returning'),
        label: 'Em retorno',
        value: '${summary.returning}',
        glyph: AppIconGlyph.logistics,
        color: AppColors.warning,
      ),
      _SummaryCard(
        key: const Key('operational_lots_summary_finalized'),
        label: 'Finalizados',
        value: '${summary.finalized}',
        glyph: AppIconGlyph.lock,
        color: AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Responsive grid: 3 cards per row on desktop, 2 on medium, 1 on
        // narrow screens — cards never share a fixed row width, so long
        // labels can never overflow.
        final columns = switch (constraints.maxWidth) {
          >= 700 => 3,
          >= 460 => 2,
          _ => 1,
        };
        final cardWidth =
            (constraints.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards)
              SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    super.key,
    required this.label,
    required this.value,
    required this.glyph,
    required this.color,
  });

  final String label;
  final String value;
  final AppIconGlyph glyph;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: AppIcon(glyph, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.white.withValues(alpha: 0.7),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyles.headlineMedium.copyWith(
                    fontSize: 22,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
