import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Compact entry row for associating roster members, rendered inside the
/// grouped linked-modules card of the quote detail.
class QuoteTeamSection extends StatelessWidget {
  const QuoteTeamSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('quote_team_section'),
      children: [
        const Icon(Icons.groups_outlined, size: 22, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Equipe do evento',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Associe colaboradores (sem escala automática)',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('quote_team_open_button'),
          onPressed: () => context.push(AppRoutes.quotesTeam(quoteId)),
          child: const Text('Gerenciar'),
        ),
      ],
    );
  }
}
