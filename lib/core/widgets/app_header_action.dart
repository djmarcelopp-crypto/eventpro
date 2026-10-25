import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';

/// Ação de topo premium do OPPER PRO: ícone linear refinado, área clicável
/// confortável, hover com destaque dourado sutil e tooltip de acessibilidade.
class AppHeaderAction extends StatefulWidget {
  const AppHeaderAction({
    super.key,
    required this.glyph,
    required this.tooltip,
    required this.onPressed,
    this.size = 22,
  });

  final AppIconGlyph glyph;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  State<AppHeaderAction> createState() => _AppHeaderActionState();
}

class _AppHeaderActionState extends State<AppHeaderAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: widget.onPressed,
      tooltip: widget.tooltip,
      iconSize: widget.size + 8,
      padding: const EdgeInsets.all(10),
      hoverColor: AppColors.primary.withValues(alpha: 0.12),
      splashColor: AppColors.primary.withValues(alpha: 0.14),
      focusColor: AppColors.primary.withValues(alpha: 0.10),
      highlightColor: Colors.transparent,
      onHover: (value) => setState(() => _hovered = value),
      icon: AppIcon(
        widget.glyph,
        size: widget.size,
        color: _hovered
            ? AppColors.primary
            : AppColors.white.withValues(alpha: 0.75),
      ),
    );
  }
}
