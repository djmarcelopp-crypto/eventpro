import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Page header for the contract editor: "← Contrato" back breadcrumb,
/// "JURÍDICO" eyebrow and "EDITAR CONTRATO" title.
class ContractEditorPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const ContractEditorPageHeader({
    super.key,
    required this.number,
    required this.onBack,
  });

  final String number;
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
      leadingWidth: 132,
      leading: Tooltip(
        message: 'Voltar',
        child: TextButton.icon(
          key: const Key('contract_editor_back_button'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back, size: 20),
          label: const Text('Contrato'),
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
            'EDITAR CONTRATO $number',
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
            children: [
              Text(
                'OPPER PRO',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
