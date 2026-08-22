import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/quote_status.dart';

class QuoteStatusBadge extends StatelessWidget {
  const QuoteStatusBadge({
    super.key,
    required this.status,
    this.prominent = false,
  });

  final QuoteStatus status;

  /// Renders a larger, bolder badge for hero contexts (quote detail).
  /// Defaults to false so the list keeps its compact appearance.
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: prominent ? 14 : 10,
        vertical: prominent ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: prominent ? 0.18 : 0.15),
        borderRadius: BorderRadius.circular(prominent ? 10 : 8),
        border: Border.all(color: status.color.withValues(alpha: 0.4)),
      ),
      child: Text(
        status.label,
        style: AppTextStyles.caption.copyWith(
          color: status.color,
          fontWeight: prominent ? FontWeight.w700 : FontWeight.w600,
          fontSize: prominent ? 13 : null,
          letterSpacing: prominent ? 0.6 : null,
        ),
      ),
    );
  }
}
