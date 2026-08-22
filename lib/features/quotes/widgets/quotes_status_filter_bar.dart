import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/quote_status.dart';

/// Status filter used by the quotes list: Todos + each quote status as a
/// premium chip row, mirroring the type filter of the other modules.
class QuotesStatusFilterBar extends StatelessWidget {
  const QuotesStatusFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final QuoteStatus? selected;
  final ValueChanged<QuoteStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _StatusChip(
          key: const Key('quotes_filter_all'),
          label: 'Todos',
          selected: selected == null,
          onTap: () => onChanged(null),
        ),
        for (final status in QuoteStatus.values)
          _StatusChip(
            key: Key('quotes_filter_${status.name}'),
            label: status.label,
            selected: selected == status,
            onTap: () => onChanged(status),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppColors.primary.withValues(alpha: 0.22),
      backgroundColor: AppColors.surfaceVariant,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      labelStyle: AppTextStyles.bodyMedium.copyWith(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? AppColors.primary : AppColors.secondaryText,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    );
  }
}
