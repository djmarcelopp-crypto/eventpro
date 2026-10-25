import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/count_formatter.dart';

/// Page header for the logistics list following the approved premium
/// navigation pattern of the Clients module: "LOGÍSTICA" eyebrow,
/// "VEÍCULOS & TRANSPORTES • N" title, back affordance on the left, and the
/// OPPER PRO brand with the "+ Novo veículo" action on the right.
class LogisticsPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const LogisticsPageHeader({
    super.key,
    required this.count,
    required this.onBack,
    required this.onNewVehicle,
    this.actions = const [],
  });

  final int count;
  final VoidCallback onBack;
  final VoidCallback onNewVehicle;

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
        key: const Key('vehicle_back_button'),
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Voltar',
        onPressed: onBack,
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LOGÍSTICA',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'VEÍCULOS & TRANSPORTES • ${CountFormatter.format(count)}',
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
                key: const Key('vehicle_brand_logo'),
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
                key: const Key('vehicle_new_button'),
                onPressed: onNewVehicle,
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
                label: const Text('Novo veículo'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
