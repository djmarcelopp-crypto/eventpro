import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/count_formatter.dart';
import 'financial_palette.dart';

/// Page header for the financial list following the approved premium
/// navigation pattern of the Clients module: "FINANCEIRO" eyebrow,
/// "FINANCEIRO • N" title, back affordance on the left, and the OPPER PRO
/// brand with the "+ Nova movimentação" action on the right.
class FinancialPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const FinancialPageHeader({
    super.key,
    required this.count,
    required this.onBack,
    required this.onNewEntry,
    this.actions = const [],
  });

  final int count;
  final VoidCallback onBack;
  final VoidCallback onNewEntry;

  /// Extra leading actions (right side, before the brand column).
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(108);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 108,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 24,
      leading: IconButton(
        key: const Key('financial_back_button'),
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Voltar',
        onPressed: onBack,
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FINANCEIRO',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'FINANCEIRO • ${CountFormatter.format(count)}',
            style: AppTextStyles.headlineMedium.copyWith(fontSize: 24),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      backgroundColor: FinancialPalette.background,
      foregroundColor: AppColors.white,
      elevation: 0,
      actions: [
        ...actions,
        Padding(
          padding: const EdgeInsets.only(right: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              InkWell(
                key: const Key('financial_brand_logo'),
                onTap: () => context.go(AppRoutes.dashboard),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    'OPPER PRO',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              FilledButton.icon(
                key: const Key('financial_new_entry_button'),
                onPressed: onNewEntry,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.background,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: AppTextStyles.labelLarge.copyWith(
                    fontSize: 14,
                    color: AppColors.background,
                  ),
                ),
                icon: const Icon(Icons.add, size: 18),
                // Em 430px (iPhone) o rótulo completo estourava a barra em
                // 41px — o cabeçalho do Financeiro tem dois textos à esquerda
                // e a marca + ação à direita. No compacto o rótulo encurta
                // (o ícone, a chave e a ação continuam os mesmos); acima de
                // 600px a barra mantém o texto aprovado.
                label: Text(
                  MediaQuery.sizeOf(context).width < 600
                      ? 'Nova'
                      : 'Nova movimentação',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Compact, discreet header action for document/access entries. Disabled
/// (onPressed null) while the destination is not implemented yet.
class FinancialHeaderIconAction extends StatelessWidget {
  const FinancialHeaderIconAction({
    super.key,
    required this.actionKey,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final Key actionKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled
        ? AppColors.white
        : AppColors.secondaryText.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: actionKey,
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: enabled
                  ? AppColors.surfaceVariant.withValues(alpha: 0.6)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: enabled
                    ? AppColors.border
                    : AppColors.border.withValues(alpha: 0.6),
              ),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
        ),
      ),
    );
  }
}
