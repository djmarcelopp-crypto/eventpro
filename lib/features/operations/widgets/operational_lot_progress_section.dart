import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../providers/lot_children_providers.dart';
import '../providers/operational_lot_progress_provider.dart';

/// PROGRESSO OPERACIONAL section of the lot detail: real derived data
/// through [OperationalLotProgress] (equipment/checklist) plus the team and
/// vehicle counts. No value is invented here.
class OperationalLotProgressSection extends ConsumerWidget {
  const OperationalLotProgressSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(operationalLotProgressProvider(lotId)).value;
    final team = ref.watch(lotTeamMembersProvider(lotId)).value;
    final vehicles = ref.watch(lotVehiclesProvider(lotId)).value;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Progresso'),
          const SizedBox(height: 16),
          _ProgressRow(
            key: const Key('operational_lot_progress_equipment'),
            label: 'EQUIPAMENTOS',
            value: progress == null
                ? '–'
                : '${progress.equipmentChecked}/${progress.equipmentTotal}',
            percent: progress?.checkPercent ?? 0,
            color: AppColors.primary,
          ),
          const SizedBox(height: 12),
          _PlainCountRow(
            key: const Key('operational_lot_progress_team'),
            label: 'EQUIPE',
            value: team == null ? '–' : '${team.length}',
          ),
          const SizedBox(height: 12),
          _PlainCountRow(
            key: const Key('operational_lot_progress_vehicles'),
            label: 'VEÍCULOS',
            value: vehicles == null ? '–' : '${vehicles.length}',
          ),
          const SizedBox(height: 12),
          _ProgressRow(
            key: const Key('operational_lot_progress_checklist'),
            label: 'CHECKLIST',
            value: progress == null
                ? '–'
                : '${progress.checklistDone}/${progress.checklistTotal}',
            percent: progress?.checklistPercent ?? 0,
            color: AppColors.primary,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: AppColors.border),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'PROGRESSO GERAL',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: AppColors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              Text(
                '${progress?.overallPercent ?? 0}%',
                key: const Key('operational_lot_progress_overall'),
                style: AppTextStyles.headlineMedium.copyWith(
                  fontSize: 22,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (progress?.overallPercent ?? 0) / 100,
              minHeight: 6,
              backgroundColor: AppColors.surfaceVariant,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    super.key,
    required this.label,
    required this.value,
    required this.percent,
    required this.color,
  });

  final String label;
  final String value;
  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            Text(
              value,
              style: AppTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 4,
            backgroundColor: AppColors.surfaceVariant,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _PlainCountRow extends StatelessWidget {
  const _PlainCountRow({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Text(
          value,
          style: AppTextStyles.titleSmall.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.white,
          ),
        ),
      ],
    );
  }
}
