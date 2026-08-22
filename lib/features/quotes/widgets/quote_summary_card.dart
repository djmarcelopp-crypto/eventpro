import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../models/quote.dart';
import '../utils/quote_detail_presenter.dart';
import 'quote_status_badge.dart';

/// Hero summary card shown at the top of the quote detail, mirroring the
/// approved reference: status, quick-read fields (cliente, evento, data,
/// local, validade) and creation/update timestamps.
class QuoteSummaryCard extends StatelessWidget {
  const QuoteSummaryCard({
    super.key,
    required this.quote,
  });

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final event = quote.eventSnapshot;
    final items = <(String, String)>[
      ('Cliente', quote.clientSnapshot.displayName),
      if (_has(event.name)) ('Evento', event.name!),
      if (event.date != null) ('Data', QuoteDetailPresenter.formatDate(event.date)),
      if (_has(event.venueName)) ('Local', event.venueName!),
      if (quote.validUntil != null)
        ('Validade', QuoteDetailPresenter.formatDate(quote.validUntil)),
    ];

    final timestamps = <String>[
      'Criado em ${QuoteDetailPresenter.formatDateTime(quote.createdAt)}',
      'Atualizado em ${QuoteDetailPresenter.formatDateTime(quote.updatedAt)}',
      if (quote.approvedAt != null)
        'Aprovado em ${QuoteDetailPresenter.formatDateTime(quote.approvedAt!)}',
    ];

    return AppCard(
      key: const Key('quote_summary_card'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(
            title: 'Dados do orçamento',
            trailing: QuoteStatusBadge(status: quote.status, prominent: true),
          ),
          const SizedBox(height: 16),
          _SummaryGrid(items: items),
          const SizedBox(height: 16),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.schedule,
                size: 14,
                color: AppColors.secondaryText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  timestamps.join('  •  '),
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static bool _has(String? value) {
    final trimmed = value?.trim();
    return trimmed != null && trimmed.isNotEmpty;
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 3 : 2;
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
                    child: _SummaryCell(
                      label: chunk[j].$1,
                      value: chunk[j].$2,
                    ),
                  ),
                ],
                for (var j = chunk.length; j < columns; j++)
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );

          if (i + columns < items.length) {
            rows.add(const SizedBox(height: 20));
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

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTextStyles.bodyLarge,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
