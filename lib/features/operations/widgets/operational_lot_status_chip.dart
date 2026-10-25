import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/operational_lot_status.dart';

/// Status chip used across the LOTES OPERACIONAIS screens.
///
/// Colors are a presentation concern (kept out of the domain): the limited
/// OPPER PRO palette is reused so every status stays on-brand.
Color operationalLotStatusColor(OperationalLotStatus status) {
  return switch (status) {
    OperationalLotStatus.planned => AppColors.secondaryText,
    OperationalLotStatus.preparing => AppColors.warning,
    OperationalLotStatus.ready => AppColors.primary,
    OperationalLotStatus.inOperation => AppColors.success,
    OperationalLotStatus.returning => AppColors.warning,
    OperationalLotStatus.review => AppColors.primary,
    OperationalLotStatus.finalized => AppColors.success,
    OperationalLotStatus.cancelled => AppColors.error,
  };
}

class OperationalLotStatusChip extends StatelessWidget {
  const OperationalLotStatusChip({
    super.key,
    required this.status,
    this.compact = false,
  });

  final OperationalLotStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = operationalLotStatusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        status.label.toUpperCase(),
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: compact ? 10 : 11,
          letterSpacing: compact ? 0.6 : 0.8,
        ),
      ),
    );
  }
}
