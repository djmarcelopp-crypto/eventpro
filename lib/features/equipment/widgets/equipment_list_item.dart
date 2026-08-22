import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/equipment.dart';
import '../models/equipment_status.dart';

/// Compact enterprise row for the equipment list, mirroring the catalog
/// pattern: icon + name/category on the left, status and quantity chips on
/// the right, with a chevron. No image is rendered in the list.
class EquipmentListItem extends StatelessWidget {
  const EquipmentListItem({
    super.key,
    required this.equipment,
    required this.categoryName,
    required this.onTap,
  });

  final Equipment equipment;
  final String categoryName;
  final VoidCallback onTap;

  Color get _statusColor => switch (equipment.status) {
        EquipmentStatus.available => AppColors.success,
        EquipmentStatus.reserved => AppColors.warning,
        EquipmentStatus.maintenance => AppColors.primary,
        EquipmentStatus.inactive => AppColors.white.withValues(alpha: 0.5),
      };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('equipment_list_item_${equipment.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AppIcon(
                  AppIconGlyph.box,
                  size: 18,
                  color: _statusColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      equipment.name,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      categoryName,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Chip(
                    label: equipment.status.label,
                    color: _statusColor,
                  ),
                  _Chip(
                    label: 'Qtd ${equipment.totalQuantity}',
                    color: AppColors.primary,
                    glyph: AppIconGlyph.stack,
                  ),
                ],
              ),
              const SizedBox(width: 8),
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
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, this.glyph});

  final String label;
  final Color color;
  final AppIconGlyph? glyph;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[
            AppIcon(glyph!, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
