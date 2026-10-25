import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../dashboard_modules.dart';

/// Module shortcut tile.
///
/// Presentation follows the approved reference: graphite surface with a hairline
/// border, a tinted icon plaque and a discreet chevron. Navigation and copy are
/// unchanged.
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
    DashboardModuleId.operations => const Color(0xFFD4AF37),
    DashboardModuleId.logistics => const Color(0xFF4FA6A6),
    DashboardModuleId.visualPreview => const Color(0xFFD4AF37),
    DashboardModuleId.contracts => const Color(0xFFB58BC3),
    DashboardModuleId.settings => const Color(0xFFA7A7B3),
  };

  static const _radius = 16.0;

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor;
    final borderRadius = BorderRadius.circular(_radius);
    return Semantics(
      button: true,
      label: '${module.title}. ${module.description}',
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(color: AppColors.white.withValues(alpha: 0.07)),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1D1D1D), Color(0xFF161616)],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            hoverColor: accent.withValues(alpha: 0.07),
            splashColor: accent.withValues(alpha: 0.10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: accent.withValues(alpha: 0.12),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.22),
                        ),
                      ),
                      child: AppIcon(module.glyph, size: 24, color: accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            module.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleSmall.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            module.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 12,
                              color: AppColors.white.withValues(alpha: 0.52),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.white.withValues(alpha: 0.26),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
