import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Paleta local do módulo Financeiro, calibrada pela referência aprovada
/// "Painel Financeiro Dark com Acentos Dourados".
///
/// É deliberadamente local: a identidade global ([AppColors]) continua sendo a
/// fonte de verdade dos demais módulos. Aqui só se ajusta o que a referência
/// do Financeiro especifica — fundo mais profundo, cartões quase pretos e
/// bordas de baixíssimo contraste.
abstract class FinancialPalette {
  /// Fundo da tela. A referência usa um grafite quase preto.
  static const Color background = Color(0xFF0B0D0F);

  /// Fundo dos cartões — um degrau acima do fundo, sem virar cinza.
  static const Color card = Color(0xFF101315);

  /// Fundo levemente mais claro para linhas de tabela/cabeçalho.
  static const Color cardRaised = Color(0xFF14181B);

  /// Borda de cartão: branco a 6% dá o traço fino da referência.
  static Color border = const Color(0xFFFFFFFF).withValues(alpha: 0.06);

  /// Borda um pouco mais visível para divisórias internas.
  static Color divider = const Color(0xFFFFFFFF).withValues(alpha: 0.05);

  /// Dourado da marca — mesma fonte de verdade do resto do app.
  static const Color gold = AppColors.primary;

  /// Verde de receita, mais luminoso que o global para ler no fundo escuro.
  static const Color income = Color(0xFF33C17E);

  /// Vermelho de despesa, mais luminoso que o global.
  static const Color expense = Color(0xFFC2484A);

  /// Âmbar de pendência.
  static const Color pending = Color(0xFFE0B83C);

  /// Azul neutro usado nas atividades de estorno.
  static const Color neutral = Color(0xFF5398C3);

  /// Texto principal.
  static const Color textPrimary = Color(0xFFF2F2F2);

  /// Texto secundário (rótulos, eixos, legendas).
  static const Color textSecondary = Color(0xFF8A8F94);

  /// Texto terciário (micro-rótulos "vs. período anterior").
  static const Color textTertiary = Color(0xFF5F656B);

  /// Degradê sutil de atmosfera: um halo dourado discreto atrás dos
  /// indicadores, retornando ao fundo profundo — como na referência.
  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [background, Color(0xFF151209), background],
    stops: [0.0, 0.16, 0.52],
  );

  /// Serie de cores para as fatias do donut de categorias.
  static const List<Color> categorySeries = [
    Color(0xFFE0B83C),
    Color(0xFF33C17E),
    Color(0xFFC2484A),
    Color(0xFF5398C3),
    Color(0xFFB07CD6),
    Color(0xFF6E7B87),
  ];
}
