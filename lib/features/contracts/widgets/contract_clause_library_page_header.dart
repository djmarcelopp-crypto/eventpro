import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Page header for the clause library: "← Contratos" back breadcrumb,
/// "JURÍDICO" eyebrow and "BIBLIOTECA DE CLÁUSULAS • N" title, with the
/// OPPER PRO brand on the right.
class ContractClauseLibraryPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const ContractClauseLibraryPageHeader({
    super.key,
    required this.count,
    required this.onBack,
  });

  final int count;
  final VoidCallback onBack;

  @override
  Size get preferredSize => const Size.fromHeight(108);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 108,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 24,
      leadingWidth: 152,
      leading: Tooltip(
        message: 'Voltar',
        child: TextButton.icon(
          key: const Key('contract_clause_library_back_button'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back, size: 20),
          label: const Text('Contratos'),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.secondaryText,
            textStyle: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'JURÍDICO',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'BIBLIOTECA DE CLÁUSULAS • $count',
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
                key: const Key('contract_clause_library_brand_logo'),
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
            ],
          ),
        ),
      ],
    );
  }
}
