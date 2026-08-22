import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/contract_status.dart';

/// Visual badge for [ContractStatus] following the premium language approved
/// in Quotes/Clients. Presentation only: `sent` is displayed as
/// "Aguardando assinatura" without touching the internal enum or database.
class ContractStatusBadge extends StatelessWidget {
  const ContractStatusBadge({
    super.key,
    required this.status,
    this.prominent = false,
  });

  final ContractStatus status;

  /// Larger, bolder badge for hero contexts (contract detail).
  final bool prominent;

  Color get _color => switch (status) {
        ContractStatus.draft => AppColors.secondaryText,
        ContractStatus.generated => AppColors.primary,
        ContractStatus.sent => AppColors.warning,
        ContractStatus.signed => AppColors.success,
        ContractStatus.cancelled => AppColors.error,
        ContractStatus.expired => AppColors.secondaryText,
      };

  String get _label => switch (status) {
        ContractStatus.draft => 'Rascunho',
        ContractStatus.generated => 'Gerado',
        ContractStatus.sent => 'Aguardando assinatura',
        ContractStatus.signed => 'Assinado',
        ContractStatus.cancelled => 'Cancelado',
        ContractStatus.expired => 'Expirado',
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: prominent ? 14 : 10,
        vertical: prominent ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: prominent ? 0.18 : 0.15),
        borderRadius: BorderRadius.circular(prominent ? 10 : 8),
        border: Border.all(color: _color.withValues(alpha: 0.4)),
      ),
      child: Text(
        _label,
        style: AppTextStyles.caption.copyWith(
          color: _color,
          fontWeight: prominent ? FontWeight.w700 : FontWeight.w600,
          fontSize: prominent ? 13 : null,
          letterSpacing: prominent ? 0.6 : null,
        ),
      ),
    );
  }
}
