import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/contract_list_summary.dart';

class ContractSummaryCards extends StatelessWidget {
  const ContractSummaryCards({super.key, required this.summary});

  final ContractListSummary summary;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _Card(
          key: const Key('contract_summary_draft'),
          label: 'Rascunho',
          value: '${summary.draft}',
          glyph: AppIconGlyph.edit,
          color: AppColors.secondaryText,
        ),
        _Card(
          key: const Key('contract_summary_sent'),
          label: 'Aguardando assinatura',
          value: '${summary.sent}',
          glyph: AppIconGlyph.send,
          color: AppColors.warning,
        ),
        _Card(
          key: const Key('contract_summary_signed'),
          label: 'Assinados',
          value: '${summary.signed}',
          glyph: AppIconGlyph.checkSeal,
          color: AppColors.success,
        ),
        _Card(
          key: const Key('contract_summary_expired'),
          label: 'Expirados',
          value: '${summary.expired}',
          glyph: AppIconGlyph.calendarX,
          color: AppColors.secondaryText,
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: AppIcon(glyph, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.mutedWhite,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
