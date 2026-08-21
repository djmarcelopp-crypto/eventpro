import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/team_list_summary.dart';

class TeamSummaryCards extends StatelessWidget {
  const TeamSummaryCards({super.key, required this.summary});

  final TeamListSummary summary;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _SummaryCard(
        key: const Key('team_summary_active'),
        label: 'Ativos',
        value: '${summary.activeCount}',
        glyph: AppIconGlyph.checkSeal,
        color: AppColors.success,
      ),
      _SummaryCard(
        key: const Key('team_summary_unavailable'),
        label: 'Indisponíveis',
        value: '${summary.unavailableCount}',
        glyph: AppIconGlyph.calendarX,
        color: AppColors.warning,
      ),
      _SummaryCard(
        key: const Key('team_summary_inactive'),
        label: 'Inativos',
        value: '${summary.inactiveCount}',
        glyph: AppIconGlyph.toggleOff,
        color: AppColors.secondaryText,
      ),
      _SummaryCard(
        key: const Key('team_summary_roles'),
        label: 'Funções',
        value: '${summary.rolesCount}',
        glyph: AppIconGlyph.tag,
        color: AppColors.primary,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        if (constraints.maxWidth >= 400) {
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final card in cards)
                SizedBox(
                  width: (constraints.maxWidth - 12) / 2,
                  child: card,
                ),
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              cards[i],
            ],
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
          Column(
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
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTextStyles.headlineMedium.copyWith(
                  fontSize: 22,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
