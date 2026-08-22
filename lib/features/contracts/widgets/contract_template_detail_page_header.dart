import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Page header for the contract template detail/editor: "← Modelos" back
/// breadcrumb, "JURÍDICO" eyebrow and "MODELO DE CONTRATO" title, with the
/// EVENTPRO brand on the right.
class ContractTemplateDetailPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const ContractTemplateDetailPageHeader({
    super.key,
    required this.onBack,
    required this.isNew,
  });

  final VoidCallback onBack;
  final bool isNew;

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
          key: const Key('contract_template_detail_back_button'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back, size: 20),
          label: const Text('Modelos'),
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
            'JURÍDICO > MODELO DE CONTRATO',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isNew ? 'NOVO MODELO' : 'EDITAR MODELO',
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
                onTap: () => Navigator.popUntil(
                  context,
                  (route) => route.isFirst,
                ),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    'EVENTPRO',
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
