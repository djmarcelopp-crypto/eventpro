import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/count_formatter.dart';

/// Page header for the LOTES OPERACIONAIS screen following the approved
/// premium navigation pattern: an eyebrow and a titled count aligned to the
/// top-left corner, back affordance on the left and the OPPER PRO brand on the
/// right.
///
/// The list is presented as OPERAÇÕES DOS EVENTOS under the OPERAÇÕES
/// umbrella. Both texts are parameters so the detail screen can keep the
/// internal LOTES OPERACIONAIS terminology.
class OperationalLotPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const OperationalLotPageHeader({
    super.key,
    required this.count,
    required this.onBack,
    this.eyebrow = 'OPERAÇÕES',
    this.title = 'LOTES OPERACIONAIS',
    this.actions = const [],
  });

  final int count;
  final VoidCallback onBack;

  /// Eyebrow above the title (e.g. OPERAÇÕES for the operations list).
  final String eyebrow;

  /// Main title (e.g. OPERAÇÕES DOS EVENTOS for the operations list).
  final String title;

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
        key: const Key('operational_lots_back_button'),
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Voltar',
        onPressed: onBack,
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$title • ${CountFormatter.format(count)}',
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
        ...actions,
        Padding(
          padding: const EdgeInsets.only(right: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              InkWell(
                key: const Key('operational_lots_brand_logo'),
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
