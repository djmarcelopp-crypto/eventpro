import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../catalog_item_type.dart';
import '../utils/catalog_count_formatter.dart';
import '../utils/catalog_list_labels.dart';

/// Page header for the catalog list following the approved visual reference:
/// "COMERCIAL" eyebrow and "CATÁLOGO • N" aligned to the top-left corner, with
/// the OPPER PRO brand and the "+ Novo ..." action on the right.
class CatalogPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const CatalogPageHeader({
    super.key,
    required this.title,
    required this.count,
    required this.typeFilter,
    required this.onNewItem,
  });

  final String title;
  final int count;
  final CatalogItemType? typeFilter;
  final VoidCallback onNewItem;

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
        key: const Key('catalog_back_button'),
        icon: const Icon(Icons.arrow_back),
        tooltip: 'Voltar',
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.dashboard);
          }
        },
      ),
      title: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMERCIAL',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${title.toUpperCase()} • ${CatalogCountFormatter.format(count)}',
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
                key: const Key('catalog_brand_logo'),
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
                key: const Key('catalog_new_button'),
                onPressed: onNewItem,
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
                label: Text(CatalogListLabels.newItemLabel(typeFilter)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
