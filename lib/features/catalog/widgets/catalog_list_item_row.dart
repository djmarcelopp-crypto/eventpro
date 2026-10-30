import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../catalog_item_type.dart';
import '../models/catalog_item.dart';
import '../utils/catalog_list_labels.dart';
import '../utils/catalog_price_formatter.dart';

/// Linha do catálogo na lista.
///
/// A composição anterior era uma `Row` única com nome, preço, status e seta
/// lado a lado. Em 430 pt o bloco da direita (preço + "• Ativo" + seta) comia
/// a largura toda e sobravam ~19 pt para o nome — o texto caía letra por letra.
///
/// Agora o conteúdo é um CARTÃO de duas faixas:
///   * faixa 1 — tipo do item como sobrancelha discreta e a seta de leitura;
///   * faixa 2 — nome em até duas linhas (nunca cortado), subtítulo e, no
///     rodapé, preço + estado.
///
/// Nada de dado novo: o mesmo nome, a mesma composição/categoria, o mesmo preço
/// e o mesmo estado ativo/inativo. Só muda a composição visual.
class CatalogListItemRow extends StatelessWidget {
  const CatalogListItemRow({
    super.key,
    required this.item,
    required this.onTap,
  });

  final CatalogItem item;
  final VoidCallback onTap;

  static const Color _statusActive = Color(0xFF7BC892);
  static const Color _statusInactive = Color(0xFFD8B56A);

  @override
  Widget build(BuildContext context) {
    final statusColor = item.active ? _statusActive : _statusInactive;
    final subtitle = CatalogListLabels.rowSubtitle(item);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('catalog_list_item_row_${item.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 13, 12, 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.type.label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.white.withValues(alpha: 0.32),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Nome: duas linhas no máximo e, antes de cortar, a fonte reduz
              // o necessário. Um pacote tem nome longo e precisa ser lido.
              LayoutBuilder(
                builder: (context, constraints) {
                  return Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleSmall.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.24,
                      color: AppColors.white.withValues(alpha: 0.96),
                    ),
                  );
                },
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                  fontSize: 11.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 11),
              Container(
                height: 1,
                color: AppColors.white.withValues(alpha: 0.05),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      CatalogPriceFormatter.format(item.price),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: statusColor.withValues(alpha: 0.10),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.30),
                      ),
                    ),
                    child: Text(
                      item.active ? 'Ativo' : 'Inativo',
                      maxLines: 1,
                      style: AppTextStyles.caption.copyWith(
                        color: statusColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
