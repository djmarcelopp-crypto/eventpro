import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/module_reader/module_reader.dart';
import '../models/quote.dart';
import '../models/quote_status.dart';
import '../utils/quote_date_formatter.dart';
import '../utils/quote_money_display.dart';

/// PAISAGEM — ficha ampliada do orçamento.
///
/// Traz a tabela de valores (subtotal, desconto, frete, total), o evento e o
/// histórico de status — todos REAIS, direto do modelo. A ficha completa
/// continua em `quotes_detail`.
class QuoteReaderPanel extends StatelessWidget {
  const QuoteReaderPanel({
    super.key,
    required this.quote,
    required this.onOpenDetail,
  });

  final Quote quote;
  final VoidCallback onOpenDetail;

  static Color _statusColor(QuoteStatus status) => switch (status) {
    QuoteStatus.approved => AppColors.success,
    QuoteStatus.sent => AppColors.primary,
    QuoteStatus.rejected || QuoteStatus.cancelled => AppColors.error,
    QuoteStatus.draft => AppColors.secondaryText,
  };

  @override
  Widget build(BuildContext context) {
    final event = quote.eventSnapshot;
    final eventDate = event.date == null
        ? null
        : QuoteDateFormatter.formatRange(event.date!, event.endDate);
    final client = quote.clientSnapshot;
    final validUntil = quote.validUntil;

    return ModuleReaderPanel(
      eyebrow: 'Orçamento ${quote.number}',
      title: client.displayName,
      subtitle: event.name?.trim().isNotEmpty == true ? event.name!.trim() : null,
      badge: ModuleReaderBadge(
        label: quote.status.label,
        color: _statusColor(quote.status),
      ),
      sections: [
        ModuleReaderSection(
          title: 'Valores',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ModuleReaderRow(
                label: 'Subtotal',
                value: QuoteMoneyDisplay.format(quote.subtotalCents),
              ),
              if (quote.discountCents > 0)
                ModuleReaderRow(
                  label: 'Desconto',
                  value: '- ${QuoteMoneyDisplay.format(quote.discountCents)}',
                ),
              if (quote.freightCents > 0)
                ModuleReaderRow(
                  label: 'Frete',
                  value: QuoteMoneyDisplay.format(quote.freightCents),
                ),
              const Divider(height: 22, color: AppColors.border),
              ModuleReaderRow(
                label: 'Total',
                value: QuoteMoneyDisplay.format(quote.totalCents),
                emphasize: true,
              ),
              const SizedBox(height: 6),
              ModuleReaderStatGrid(
                stats: [
                  ModuleReaderStat(
                    label: 'Itens',
                    value: '${quote.items.length}',
                  ),
                  ModuleReaderStat(
                    label: 'Revisão',
                    value: '${quote.revision}',
                  ),
                  ModuleReaderStat(
                    label: 'Validade',
                    value: validUntil == null
                        ? 'Sem prazo'
                        : QuoteDateFormatter.formatShort(validUntil),
                  ),
                ],
              ),
            ],
          ),
        ),
        ModuleReaderSection(
          title: 'Evento e cliente',
          child: Column(
            children: [
              ModuleReaderRow(
                label: 'Evento',
                value: event.name?.trim().isNotEmpty == true
                    ? event.name!.trim()
                    : 'Não informado',
              ),
              ModuleReaderRow(
                label: 'Data',
                value: eventDate ?? 'A definir',
              ),
              if (event.venueName?.trim().isNotEmpty == true)
                ModuleReaderRow(label: 'Local', value: event.venueName!.trim()),
              ModuleReaderRow(label: 'Cliente', value: client.displayName),
              if (client.phone?.trim().isNotEmpty == true)
                ModuleReaderRow(label: 'Telefone', value: client.phone!.trim()),
              if (client.email?.trim().isNotEmpty == true)
                ModuleReaderRow(label: 'E-mail', value: client.email!.trim()),
            ],
          ),
        ),
        if (quote.items.isNotEmpty)
          ModuleReaderSection(
            title: 'Itens do orçamento',
            trailing: Text(
              '${quote.items.length}',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
            child: Column(
              children: [
                for (final item in quote.items.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          QuoteMoneyDisplay.format(item.lineTotalCents),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (quote.items.length > 8)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '+ ${quote.items.length - 8} itens na ficha completa',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (quote.statusHistory.isNotEmpty)
          ModuleReaderSection(
            title: 'Histórico',
            child: Column(
              children: [
                for (final entry in quote.statusHistory.reversed.take(6))
                  ModuleReaderRow(
                    label: QuoteDateFormatter.formatShort(entry.changedAt),
                    value: entry.newStatus.label,
                  ),
              ],
            ),
          ),
        ModuleReaderSection(
          title: 'Registro',
          child: Column(
            children: [
              ModuleReaderRow(
                label: 'Criado em',
                value: QuoteDateFormatter.formatShort(quote.createdAt),
              ),
              ModuleReaderRow(
                label: 'Atualizado em',
                value: QuoteDateFormatter.formatShort(quote.updatedAt),
              ),
              if (quote.responsibleName?.trim().isNotEmpty == true)
                ModuleReaderRow(
                  label: 'Responsável',
                  value: quote.responsibleName!.trim(),
                ),
              if (quote.paymentTerms?.trim().isNotEmpty == true)
                ModuleReaderRow(
                  label: 'Pagamento',
                  value: quote.paymentTerms!.trim(),
                ),
            ],
          ),
        ),
      ],
      actions: [
        ModuleReaderAction(
          label: 'Abrir orçamento',
          icon: Icons.open_in_new_rounded,
          primary: true,
          onPressed: onOpenDetail,
        ),
      ],
    );
  }
}
