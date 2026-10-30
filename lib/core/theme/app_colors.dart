import 'package:flutter/material.dart';

abstract class AppColors {
  static const Color background = Color(0xFF121212);
  static const Color surface = Color(0xFF1E1E1E);
  static const Color surfaceVariant = Color(0xFF242424);
  static const Color primary = Color(0xFFD4AF37);
  static const Color white = Color(0xFFFFFFFF);
  static const Color mutedWhite = Color(0xFFEAEAEA);
  static const Color secondaryText = Color(0xFFBEBEBE);
  static const Color border = Color(0xFF2A2A2A);
  static const Color success = Color(0xFF2E8B57);
  static const Color warning = Color(0xFFFFC107);
  static const Color error = Color(0xFFCF6679);
  static const Color whatsapp = Color(0xFF25D366);

  // ── Acabamento premium (Home mobile) ──────────────────────────────────────
  //
  // O filete dos cartões é NEUTRO, não dourado: o dourado é reservado para a
  // identidade (marca, nome, ícones e ações). Amostrado na referência de
  // acabamento: borda de cartão em ~#38383A, painel em ~#2A2A2C e caixas do
  // cabeçalho um passo acima, num grafite levemente quente.
  static const Color hairline = Color(0xFF3C3C3E);
  static const Color hairlineDim = Color(0xFF2A2A2C);
  static const Color hairlineWarm = Color(0xFF55524B);

  /// Dourado suave das ações curtas ("Ver todos", "Ver agenda").
  ///
  /// O #F4CE55 anterior puxava para o amarelo e chamava mais atenção que a
  /// própria informação; este champanhe mantém a família do ouro sem virar luz.
  static const Color goldMuted = Color(0xFFE3C48F);
}
