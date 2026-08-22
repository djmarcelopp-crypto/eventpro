import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../catalog_item_type.dart';
import '../utils/catalog_count_formatter.dart';
import '../utils/catalog_list_labels.dart';

/// Pagination bar used by the catalog list, mirroring the approved reference:
/// the "Mostrando 12 de 42 pacotes" counter on the left and clickable page
/// numbers on the right (the current page is highlighted in gold).
class CatalogPaginationBar extends StatelessWidget {
  const CatalogPaginationBar({
    super.key,
    required this.page,
    required this.pageSize,
    required this.totalItems,
    required this.totalPages,
    required this.typeFilter,
    required this.onPageChanged,
  });

  /// Zero-based index of the current page.
  final int page;
  final int pageSize;
  final int totalItems;
  final int totalPages;
  final CatalogItemType? typeFilter;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    if (totalItems == 0 || totalPages <= 1) {
      return const SizedBox.shrink();
    }

    final label = CatalogListLabels.pluralLabel(typeFilter);
    final counter =
        'Mostrando $pageSize de ${CatalogCountFormatter.format(totalItems)} $label';

    return Row(
      children: [
        Expanded(
          child: Text(
            counter,
            style: AppTextStyles.bodyMedium.copyWith(fontSize: 13),
          ),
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
      ],
    );
  }

  /// Clickable page numbers with ellipses at the edges for large ranges.
  /// Returns [int] for page indexes (zero-based) and `null` for an ellipsis.
  static List<int?> _visiblePages(int totalPages, int current) {
    if (totalPages <= 9) {
      return [for (var i = 0; i < totalPages; i++) i];
    }

    final start = (current - 2).clamp(1, totalPages - 5);
    final end = (current + 2).clamp(4, totalPages - 2);
    return [
      0,
      if (start > 1) null,
      for (var i = start; i <= end; i++) i,
      if (end < totalPages - 2) null,
      totalPages - 1,
    ];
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
