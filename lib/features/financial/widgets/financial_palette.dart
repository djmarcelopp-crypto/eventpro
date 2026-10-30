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
  /// Fundo da tela — PRETO, o mesmo das outras cinco telas de módulo e da Home
  /// mobile. Antes era um grafite quase preto (#0B0D0F) só deste módulo: na
  /// mesma sessão, trocar de aba mudava o tom do fundo.
  static const Color background = Color(0xFF000000);

  /// Fundo dos cartões — o MESMO do `AppCard` de Clientes (#1E1E1E). A
  /// superfície quase preta que existia aqui deixava os cartões invisíveis no
  /// preto do fundo.
  static const Color card = AppColors.surface;

  /// Fundo levemente mais claro para linhas de tabela/cabeçalho.
  static const Color cardRaised = AppColors.surfaceVariant;

  /// Filete do cartão — o mesmo do `AppCard` de Clientes.
  static const Color border = AppColors.border;

  /// Borda um pouco mais discreta para divisórias internas.
  static const Color divider = AppColors.border;

  /// Dourado da marca — a mesma fonte de verdade do resto do app.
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

  /// Texto secundário (rótulos, eixos, legendas). #8A8F94 media ~4,6:1 sobre o
  /// cartão; para o público 45+ um passo acima resolve sem virar branco.
  static const Color textSecondary = Color(0xFFA8ADB3);

  /// Texto terciário (micro-rótulos "vs. período anterior").
  static const Color textTertiary = Color(0xFF7C8288);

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
