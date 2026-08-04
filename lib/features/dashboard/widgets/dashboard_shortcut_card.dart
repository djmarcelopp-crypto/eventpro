import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../dashboard_modules.dart';

class DashboardShortcutCard extends StatelessWidget {
  const DashboardShortcutCard({super.key, required this.module, this.onTap});

  final DashboardModule module;
  final VoidCallback? onTap;

  Color get _accentColor => switch (module.id) {
    DashboardModuleId.clients => const Color(0xFF6FA8DC),
    DashboardModuleId.catalog => const Color(0xFFD7A84A),
    DashboardModuleId.quotes => const Color(0xFFE0B84F),
    DashboardModuleId.agenda => const Color(0xFF7E9FD4),
    DashboardModuleId.financial => const Color(0xFF5DBB8A),
    DashboardModuleId.equipment => const Color(0xFFC9925B),
    DashboardModuleId.team => const Color(0xFF9B82C4),
    DashboardModuleId.logistics => const Color(0xFF4FA6A6),
    DashboardModuleId.contracts => const Color(0xFFB58BC3),
    DashboardModuleId.billing => const Color(0xFF64A77A),
    DashboardModuleId.settings => const Color(0xFFA7A7B3),
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${module.title}. ${module.description}',
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(module.icon, size: 32, color: _accentColor),
                  const SizedBox(height: 16),
                  Text(
                    module.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    module.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
