import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/count_formatter.dart';

/// Page header for the invoicing list following the approved premium
/// navigation pattern of the Clients module: "FINANCEIRO" eyebrow,
/// "FATURAMENTO • N" title, back affordance on the left, and the OPPER PRO
/// brand with the "+ Novo faturamento" action on the right.
class InvoicesPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const InvoicesPageHeader({
    super.key,
    required this.count,
    required this.onBack,
    required this.onNewInvoice,
  });

  final int count;
  final VoidCallback onBack;
  final VoidCallback onNewInvoice;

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
        key: const Key('invoice_back_button'),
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
            'FATURAMENTO • ${CountFormatter.format(count)}',
            style: AppTextStyles.headlineMedium.copyWith(fontSize: 24),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.white,
      elevation: 0,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              InkWell(
                key: const Key('invoice_brand_logo'),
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
                key: const Key('invoice_create_button'),
                onPressed: onNewInvoice,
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
                label: const Text('Novo faturamento'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
