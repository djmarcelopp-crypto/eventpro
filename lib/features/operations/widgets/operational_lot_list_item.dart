import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/brazilian_date_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/lot_team_member.dart';
import '../models/operational_lot.dart';
import '../providers/lot_children_providers.dart';
import '../providers/operational_lot_progress_provider.dart';
import 'operational_lot_status_chip.dart';

/// Compact enterprise row for the LOTES OPERACIONAIS list, mirroring the
/// catalog/equipment pattern: number/event/client/date on the left, status
/// chip + progress on the right, chevron at the end. No photos.
class OperationalLotListItem extends ConsumerWidget {
  const OperationalLotListItem({
    super.key,
    required this.lot,
    required this.onTap,
  });

  final OperationalLot lot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(operationalLotProgressProvider(lot.id));
    final progress = progressAsync.value;
    final teamAsync = ref.watch(lotTeamMembersProvider(lot.id));
    final responsible = teamAsync.value
        ?.where((member) => member.isResponsible)
        .firstOrNull;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('operational_lot_list_item_${lot.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const AppIcon(
                  AppIconGlyph.operations,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lot.number,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (lot.eventName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        lot.eventName!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.mutedWhite,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      _subtitleLine(lot),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  OperationalLotStatusChip(status: lot.status, compact: true),
                  const SizedBox(height: 4),
                  Text(
                    responsible == null
                        ? ''
                        : 'Resp. ${responsible.name}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 76,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${progress?.overallPercent ?? 0}%',
                      style: AppTextStyles.titleSmall.copyWith(
                        fontSize: 13,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: (progress?.overallPercent ?? 0) / 100,
                        minHeight: 4,
                        backgroundColor: AppColors.surfaceVariant,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const AppIcon(
                AppIconGlyph.chevronRight,
                color: AppColors.primary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _subtitleLine(OperationalLot lot) {
    final parts = <String>[
      if (lot.clientName != null) lot.clientName!,
      if (lot.eventDate != null)
        BrazilianDateFormat.format(lot.eventDate!.toLocal()),
      if (lot.venueName != null) lot.venueName!,
    ];
    return parts.isEmpty ? '' : parts.join(' • ');
  }
}

extension on Iterable<LotTeamMember> {
  LotTeamMember? get firstOrNull {
    for (final member in this) {
      return member;
    }
    return null;
  }
}
