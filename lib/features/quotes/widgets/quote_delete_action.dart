import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// D0 — destructive action to physically delete a quote. Kept deliberately
/// discrete (plain destructive button at the bottom of the detail) so the
/// approved quote screens are not redesigned.
class QuoteDeleteAction extends StatelessWidget {
  const QuoteDeleteAction({
    super.key,
    required this.onDelete,
    this.disabled = false,
  });

  final VoidCallback onDelete;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: const Key('quote_detail_delete_button'),
      onPressed: disabled ? null : onDelete,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.error,
        side: BorderSide(color: AppColors.error.withValues(alpha: 0.6)),
      ),
      icon: const Icon(Icons.delete_outline, size: 18),
      label: const Text('Excluir orçamento'),
    );
  }
}
