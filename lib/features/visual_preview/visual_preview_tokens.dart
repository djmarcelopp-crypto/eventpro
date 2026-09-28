import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Tokens de identidade do módulo Visualização Premium.
///
/// Segue o mesmo princípio do `AgendaProTokens`: referencia o `AppColors`
/// oficial (fonte única de verdade) e adiciona apenas o que o tema global não
/// fornece. Dourado escasso (ação principal), grafite como corpo e neutros
/// para texto — coerente com o Design System homologado.
abstract final class VisualPreviewTokens {
  static const Color background = AppColors.background; // #121212
  static const Color surface = AppColors.surface; // #1E1E1E
  static const Color surfaceVariant = AppColors.surfaceVariant; // #242424
  static const Color border = AppColors.border; // #2A2A2A

  static const Color gold = AppColors.primary; // #D4AF37
  static const Color onGold = AppColors.background; // #121212

  static const Color textPrimary = AppColors.white;
  static const Color textSecondary = AppColors.secondaryText; // #BEBEBE
  static const Color textMuted = Color(0xFF8E8E8E);

  static const Color success = AppColors.success;
  static const Color error = AppColors.error;

  static const double radiusCard = 20.0;
  static const double radiusCell = 12.0;
  static const double radiusPill = 999.0;

  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 16.0;
  static const double spaceLg = 24.0;
  static const double spaceXl = 32.0;

  static const double borderThin = 1.0;

  /// Título de seção uppercase dourado com barra — mesmo padrão do sistema.
  static const TextStyle overlineStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: gold,
    letterSpacing: 1.4,
  );

  /// Glow dourado sutil usado no estado "gerando" do preview.
  static List<BoxShadow> goldGlow() {
    return [
      BoxShadow(
        color: gold.withValues(alpha: 0.22),
        blurRadius: 18,
        spreadRadius: 2,
        offset: Offset.zero,
      ),
    ];
  }
}
