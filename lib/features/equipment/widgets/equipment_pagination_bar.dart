import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/count_formatter.dart';

/// Pagination bar used by the equipment list, mirroring the approved
/// reference: the "1–50 de 1.248" counter on the left and the navigation
/// controls on the right ("‹ Anterior" / page numbers with ellipses /
/// "Próxima ›").
class EquipmentPaginationBar extends StatelessWidget {
  const EquipmentPaginationBar({
    super.key,
    required this.page,
    required this.pageSize,
    required this.totalItems,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
    required this.onPageChanged,
  });

  /// Zero-based index of the current page.
  final int page;
  final int pageSize;
  final int totalItems;
  final int totalPages;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    if (totalItems == 0) {
      return const SizedBox.shrink();
    }

    final start = (page * pageSize) + 1;
    final end = ((page + 1) * pageSize).clamp(1, totalItems).toInt();
    final counter =
        '${CountFormatter.format(start)}–'
        '${CountFormatter.format(end)} de '
        '${CountFormatter.format(totalItems)}';

    final controls = Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _NavButton(
          key: const Key('equipment_pagination_previous'),
          label: '‹ Anterior',
          onTap: page > 0 ? onPrevious : null,
        ),
        for (final entry in _visiblePages(totalPages, page)) ...[
          if (entry == null)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '…',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 13),
              ),
            )
          else
            _PageButton(
              page: entry,
              selected: entry == page,
              onTap: () => onPageChanged(entry),
            ),
        ],
        _NavButton(
          key: const Key('equipment_pagination_next'),
          label: 'Próxima ›',
          onTap: page + 1 < totalPages ? onNext : null,
        ),
      ],
    );

    return Row(
      children: [
        Text(
          counter,
          style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
        ),
        const SizedBox(width: 12),
        const Spacer(),
        Flexible(child: controls),
      ],
    );
  }

  /// Clickable page numbers with ellipses at the edges for large ranges.
  /// Returns [int] for page indexes (zero-based) and `null` for an ellipsis.
  static List<int?> _visiblePages(int totalPages, int current) {
    if (totalPages <= 7) {
      return [for (var i = 0; i < totalPages; i++) i];
    }

    final start = (current - 2).clamp(1, totalPages - 6);
    final end = (current + 2).clamp(4, totalPages - 3);
    return [
      0,
      if (start > 1) null,
      for (var i = start; i <= end; i++) i,
      if (end < totalPages - 3) null,
      totalPages - 1,
    ];
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    super.key,
    required this.label,
    this.onTap,
  });

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: enabled ? AppColors.border : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: enabled ? AppColors.primary : AppColors.secondaryText,
          ),
        ),
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.page,
    required this.selected,
    required this.onTap,
  });

  final int page;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.secondaryText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.transparent,
          ),
        ),
        child: Text(
          '${page + 1}',
          style: AppTextStyles.bodyMedium.copyWith(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ),
    );
  }
}
