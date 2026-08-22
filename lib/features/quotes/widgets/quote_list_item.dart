import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/quote.dart';
import '../state/quote_form_state.dart';
import 'quote_status_badge.dart';

/// Row shown in the quotes list, mirroring the approved premium list pattern:
/// client name and status on the top line, quote number as a gold eyebrow,
/// event summary below, and total/validity on the right with a chevron.
class QuoteListItem extends StatelessWidget {
  const QuoteListItem({
    super.key,
    required this.quote,
    this.onTap,
  });

  final Quote quote;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final eventName = quote.eventSnapshot.name?.trim() ?? '';
    final eventDate = QuoteListPresenter.formatEventDate(quote);
    final eventParts = <String>[
      if (eventName.isNotEmpty) eventName,
      if (eventDate != '—') eventDate,
      QuoteListPresenter.formatItemsCount(quote),
    ];

    final row = Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('quote_list_item_tap_${quote.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            QuoteListPresenter.clientName(quote),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleSmall.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        QuoteStatusBadge(status: quote.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      quote.number,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      eventParts.join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    QuoteListPresenter.formatTotal(quote),
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Validade: ${QuoteListPresenter.formatValidUntil(quote)}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );

    return KeyedSubtree(
      key: Key('quote_list_item_${quote.id}'),
      child: row,
    );
  }
}
