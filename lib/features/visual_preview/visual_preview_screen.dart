import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/feedback/app_empty_state.dart';
import '../quotes/models/quote.dart';
import '../quotes/providers/quotes_provider.dart';
import '../quotes/utils/quote_date_formatter.dart';
import '../quotes/utils/quote_money_display.dart';
import '../quotes/widgets/quote_status_badge.dart';
import 'visual_preview_tokens.dart';

/// Tela de entrada do módulo Visualização Premium.
///
/// Lista os orçamentos reais existentes para que o usuário escolha qual evento
/// será transformado em um render conceitual premium. Nenhum dado é digitado
/// manualmente — tudo vem do OPPER PRO.
class VisualPreviewScreen extends ConsumerWidget {
  const VisualPreviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotes = ref.watch(quotesProvider);
    final sorted = List<Quote>.of(quotes)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      key: const Key('visual_preview_screen'),
      appBar: AppPageHeader(title: 'Visualização Premium'),
      backgroundColor: AppColors.background,
      body: sorted.isEmpty
          ? AppEmptyState(
              key: const Key('visual_preview_empty'),
              title: 'Nenhum evento disponível',
              message:
                  'Crie um orçamento com os dados do evento para começar a '
                  'gerar visualizações premium.',
              icon: Icons.auto_awesome_outlined,
              primaryActionLabel: 'Ir para Orçamentos',
              onPrimaryAction: () => context.go(AppRoutes.quotes),
            )
          : ListView(
              key: const Key('visual_preview_list'),
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              children: [
                Text(
                  'Selecione um orçamento para gerar a visualização premium '
                  'do evento.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: VisualPreviewTokens.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                for (final quote in sorted) ...[
                  _QuoteCard(quote: quote),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final eventName = quote.eventSnapshot.name?.trim() ?? '';
    final date = quote.eventSnapshot.date;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('visual_preview_quote_${quote.id}'),
        onTap: () => context.push(AppRoutes.visualPreviewDetail(quote.id)),
        borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCard),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: VisualPreviewTokens.surface,
            borderRadius: BorderRadius.circular(VisualPreviewTokens.radiusCard),
            border: Border.all(color: VisualPreviewTokens.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: VisualPreviewTokens.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  size: 22,
                  color: VisualPreviewTokens.gold,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eventName.isEmpty
                          ? quote.clientSnapshot.displayName
                          : eventName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        quote.number,
                        if (date != null) QuoteDateFormatter.format(date),
                        quote.clientSnapshot.displayName,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: VisualPreviewTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    QuoteMoneyDisplay.format(quote.totalCents),
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  QuoteStatusBadge(status: quote.status),
                ],
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: VisualPreviewTokens.gold,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
