import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_header_action.dart';

/// Page header for the contract templates screen: "← Contratos" back
/// breadcrumb, "CONTRATOS" eyebrow and "Modelos de contrato" title, with the
/// add action and the OPPER PRO brand on the right.
class ContractTemplatesPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const ContractTemplatesPageHeader({
    super.key,
    required this.count,
    required this.onBack,
    required this.onAdd,
  });

  final int count;
  final VoidCallback onBack;
  final VoidCallback onAdd;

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
          key: const Key('contract_templates_back_button'),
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
            'Modelos de contrato • $count',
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
        AppHeaderAction(
          key: const Key('contract_template_add'),
          glyph: AppIconGlyph.add,
          tooltip: 'Novo modelo',
          onPressed: onAdd,
        ),
        Padding(
          padding: const EdgeInsets.only(right: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              InkWell(
                key: const Key('contract_templates_brand_logo'),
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
