import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../models/lot_movement_kind.dart';
import '../providers/lot_checklist_items_controller.dart';
import '../providers/lot_children_providers.dart';
import '../providers/lot_equipment_items_controller.dart';
import '../providers/lot_movements_provider.dart';

/// PENDÊNCIAS — visual read of what still blocks a smooth operation.
///
/// Real data only: unchecked equipment lines, undone checklist items and a
/// pending vehicle departure (no departure movement yet). When nothing is
/// pending the section shows the strong "OPERAÇÃO PRONTA" indicator. No
/// number is invented here.
class OperationalLotPendingSection extends ConsumerWidget {
  const OperationalLotPendingSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipment = ref.watch(lotEquipmentItemsProvider(lotId)).value;
    final checklist = ref.watch(lotChecklistItemsProvider(lotId)).value;
    final vehicles = ref.watch(lotVehiclesProvider(lotId)).value;
    final movements = ref.watch(lotMovementsProvider(lotId)).value;

    final pendingEquipment =
        equipment?.where((item) => !item.isFullyChecked).length ?? 0;
    final pendingChecklist =
        checklist?.where((item) => !item.isDone).length ?? 0;
    final hasDeparture =
        movements?.any(
          (movement) => movement.kind == LotMovementKind.departure,
        ) ??
        false;
    final pendingDeparture = (vehicles?.isNotEmpty ?? false) && !hasDeparture
        ? (vehicles?.length ?? 0)
        : 0;

    final pendingItems = <({IconData icon, String label, Color color})>[
      if (pendingEquipment > 0)
        (
          icon: Icons.inventory_2_outlined,
          label:
              'EQUIPAMENTOS • ${pendingEquipment == 1 ? '1 item não conferido' : '$pendingEquipment itens não conferidos'}',
          color: AppColors.warning,
        ),
      if (pendingChecklist > 0)
        (
          icon: Icons.checklist_rounded,
          label:
              'CHECKLIST • ${pendingChecklist == 1 ? '1 pendência' : '$pendingChecklist pendências'}',
          color: AppColors.warning,
        ),
      if (pendingDeparture > 0)
        (
          icon: Icons.local_shipping_outlined,
          label:
              'VEÍCULOS • ${pendingDeparture == 1 ? '1 saída pendente' : '$pendingDeparture saídas pendentes'}',
          color: AppColors.warning,
        ),
    ];

    final isReady = pendingItems.isEmpty;

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Pendências'),
          const SizedBox(height: 14),
          if (isReady)
            _ReadyIndicator()
          else ...[
            for (final pending in pendingItems) ...[
              _PendingRow(
                icon: pending.icon,
                label: pending.label,
                color: pending.color,
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 2),
            Text(
              'Acompanhe a conferência para liberar a operação.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.white.withValues(alpha: 0.85),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadyIndicator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('operational_lot_operation_ready'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, size: 18, color: AppColors.success),
          const SizedBox(width: 10),
          Text(
            'OPERAÇÃO PRONTA',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 12,
              color: AppColors.success,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
