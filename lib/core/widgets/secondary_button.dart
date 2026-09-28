import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Outlined secondary action button — pair with [PrimaryButton].
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.expand = true,
    this.icon,
    this.iconWidget,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;
  final IconData? icon;

  /// Optional premium line icon; takes precedence over [icon] when provided.
  final Widget? iconWidget;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
      icon:
          iconWidget ??
          (icon == null ? const SizedBox.shrink() : Icon(icon, size: 18)),
      label: Text(label),
    );

    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}
