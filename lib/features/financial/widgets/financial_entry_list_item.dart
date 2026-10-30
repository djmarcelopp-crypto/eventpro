import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/financial_entry.dart';
import '../models/financial_entry_status.dart';
import '../models/financial_flow_kind.dart';
import '../utils/financial_display_formatter.dart';

/// Cartão de lançamento do Financeiro.
///
/// Antes era uma única `Row`: fio de cor, descrição, valor e seta disputando a
/// mesma linha. Em 430 pt o valor (`+R$ 6.400,00`) tomava ~200 pt e sobravam
/// ~110 pt para a descrição — o texto caía letra por letra e o valor encostava
/// na borda. Agora o cartão tem DUAS faixas:
///
///   * faixa 1 — o que aconteceu: descrição (duas linhas) e o valor à direita;
///   * faixa 2 — o contexto: data · tipo · estado e a categoria.
///
/// O valor continua na primeira faixa porque é a informação que o olho procura
/// primeiro; ele só deixou de dividir espaço com a categoria. Nada de dado
/// novo ou removido.
class FinancialEntryListItem extends StatelessWidget {
  const FinancialEntryListItem({
    super.key,
    required this.entry,
    required this.onTap,
    this.categoryName,
    this.quoteLabel,
  });

  final FinancialEntry entry;
  final VoidCallback onTap;
  final String? categoryName;
  final String? quoteLabel;

  @override
  Widget build(BuildContext context) {
    final kindColor = entry.kind.color;
    final amountPrefix = entry.isIncome ? '+' : '−';
    final hasCategory = categoryName != null && categoryName!.isNotEmpty;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    entry.description,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontSize: 15,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                // O valor nunca quebra: se faltar largura, a fonte reduz.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      '$amountPrefix'
                      '${FinancialDisplayFormatter.money(entry.amountCents)}',
                      maxLines: 1,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: kindColor,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      FinancialDisplayFormatter.civilDate(entry.date),
                      entry.kind.label,
                      entry.status.label,
                    ].join('  ·  '),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                      fontSize: 11.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.white.withValues(alpha: 0.30),
                  size: 20,
                ),
              ],
            ),
            if (hasCategory || (quoteLabel?.isNotEmpty ?? false)) ...[
              const SizedBox(height: 9),
              Container(
                height: 1,
                color: AppColors.white.withValues(alpha: 0.05),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (hasCategory)
                    Expanded(
                      child: Text(
                        categoryName!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.white.withValues(alpha: 0.52),
                          fontSize: 11.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    )
                  else
                    const Spacer(),
                  if (quoteLabel != null && quoteLabel!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        quoteLabel!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
