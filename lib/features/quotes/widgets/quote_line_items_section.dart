import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../models/quote_line_item.dart';
import '../utils/quote_detail_presenter.dart';
import '../utils/quote_package_line_presenter.dart';
import 'quote_line_package_components.dart';

/// Clean vertical list of quote line items, mirroring the approved premium
/// list pattern: one row per item separated by a hairline, with the name on
/// the left and the line total in gold on the right.
class QuoteLineItemsSection extends StatefulWidget {
  const QuoteLineItemsSection({
    super.key,
    required this.items,
    this.collapsedLimit = 6,
  });

  final List<QuoteLineItem> items;
  final int collapsedLimit;

  @override
  State<QuoteLineItemsSection> createState() => _QuoteLineItemsSectionState();
}

class _QuoteLineItemsSectionState extends State<QuoteLineItemsSection> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final shouldCollapse = widget.items.length > widget.collapsedLimit;
    final visibleItems = !shouldCollapse || _expanded
        ? widget.items
        : widget.items.take(widget.collapsedLimit).toList();

    return AppCard(
      key: const Key('quote_line_items_section'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(
            title: 'Itens do orçamento (${widget.items.length})',
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < visibleItems.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.border,
              ),
            QuoteLineItemRow(item: visibleItems[i]),
          ],
          if (shouldCollapse) ...[
            const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.border,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: Key(
                  _expanded
                      ? 'quote_items_show_less_button'
                      : 'quote_items_show_all_button',
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(
                  _expanded
                      ? 'Mostrar menos'
                      : 'Mostrar todos os itens',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class QuoteLineItemRow extends StatelessWidget {
  const QuoteLineItemRow({
    super.key,
    required this.item,
  });

  final QuoteLineItem item;

  @override
  Widget build(BuildContext context) {
    final description = item.description?.trim();

    return Padding(
      key: Key('quote_line_item_row_${item.catalogItemId}'),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (item.isPackageLine) const QuotePackageBadge(),
                    Text(
                      item.name,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                QuoteDetailPresenter.formatMoney(item.lineTotalCents),
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (item.isPackageLine) ...[
            const SizedBox(height: 6),
            Text(
              QuotePackageLinePresenter.includedItemsSummary(
                item.packageComponents,
              ),
              key: Key('quote_detail_package_summary_${item.catalogItemId}'),
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
          if (description != null && description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              description,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${QuoteDetailPresenter.formatQuantity(item.quantity)} × ${item.unit}',
                style: AppTextStyles.caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'Preço unitário: ${QuoteDetailPresenter.formatMoney(item.unitPriceCents)}',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          if (item.isPackageLine) ...[
            const SizedBox(height: 8),
            QuoteLinePackageComponents(
              components: item.packageComponents!,
              lineQuantity: item.quantity,
              compact: true,
            ),
          ],
        ],
      ),
    );
  }
}
