import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Entry row for the "✨ Visualização Premium IA" module, rendered inside the
/// grouped linked-modules card of the quote detail.
class QuoteVisualConceptSection extends StatelessWidget {
  const QuoteVisualConceptSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('quote_visual_concept_section'),
      children: [
        const Icon(
          Icons.auto_awesome_outlined,
          size: 22,
          color: AppColors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '✨ Visualização Premium IA',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Gere o conceito visual premium do evento a partir do orçamento',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
        TextButton(
          key: const Key('quote_visual_concept_open_button'),
          onPressed: () => context.push(AppRoutes.visualPreviewDetail(quoteId)),
          child: const Text('Abrir'),
        ),
      ],
    );
  }
}
