import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../utils/quote_detail_presenter.dart';
import 'quote_detail_row.dart';

class QuoteDetailSection extends StatelessWidget {
  const QuoteDetailSection({
    super.key,
    required this.title,
    required this.items,
    this.footer,
  });

  final String title;
  final List<QuoteDetailItem> items;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && footer == null) {
      return const SizedBox.shrink();
    }

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: title),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 16),
            if (items.length == 1)
              QuoteDetailRow(
                label: items.single.label,
                value: items.single.value,
              )
            else
              _ItemsGrid(items: items),
          ],
          if (footer != null) ...[
            if (items.isNotEmpty) const SizedBox(height: 16),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _ItemsGrid extends StatelessWidget {
  const _ItemsGrid({required this.items});

  final List<QuoteDetailItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 2 : 1;
        final rows = <Widget>[];

        for (var i = 0; i < items.length; i += columns) {
          final end = math.min(i + columns, items.length);
          final chunk = items.sublist(i, end);

          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < chunk.length; j++) ...[
                  if (j > 0) const SizedBox(width: 24),
                  Expanded(
                    child: QuoteDetailRow(
                      label: chunk[j].label,
                      value: chunk[j].value,
                    ),
                  ),
                ],
                for (var j = chunk.length; j < columns; j++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );

          if (i + columns < items.length) {
            rows.add(const SizedBox(height: 4));
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rows,
        );
      },
    );
  }
}
