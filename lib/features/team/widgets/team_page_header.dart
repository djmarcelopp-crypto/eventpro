import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/count_formatter.dart';

/// Page header for the team module following the approved premium navigation
/// pattern: "EQUIPE" eyebrow and a configurable title aligned to the top-left
/// corner, back affordance on the left and the OPPER PRO brand on the right.
class TeamPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const TeamPageHeader({
    super.key,
    required this.title,
    this.count,
    this.backKey,
    required this.onBack,
    this.actions = const [],
  });

  final String title;

  /// Optional counter appended as "TITLE • N" (formatted with thousand
  /// separator). `null` renders the title alone.
  final int? count;

  /// Key for the back affordance (defaults to a team-generic key when absent).
  final Key? backKey;

  final VoidCallback onBack;

  /// Extra leading actions (right side, before the brand column).
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(108);

  @override
  Widget build(BuildContext context) {
    final suffix = count == null ? '' : ' • ${CountFormatter.format(count!)}';
    return AppBar(
      toolbarHeight: 108,
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 24,
      leading: IconButton(
        key: backKey ?? const Key('team_back_button'),
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Voltar',
        onPressed: onBack,
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'EQUIPE',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$title$suffix',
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
                key: const Key('team_brand_logo'),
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
