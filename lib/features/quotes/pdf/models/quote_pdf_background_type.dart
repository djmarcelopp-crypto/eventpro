import 'package:flutter/material.dart';

/// The visual background applied to the generated budget PDF.
///
/// - [QuotePdfBackgroundType.white]: neutral white paper, the classic
///   "Básico" model (default).
/// - [QuotePdfBackgroundType.darkPremium]: a premium dark backdrop.
/// - [QuotePdfBackgroundType.letterhead]: a user-provided image as the paper.
/// - [QuotePdfBackgroundType.executive]: a white letterhead with high-end
///   editorial layout and gold accents.
enum QuotePdfBackgroundType {
  white(
    'Básico',
    summary: 'Sóbrio e clássico',
    icon: Icons.article_outlined,
    accent: Color(0xFFB8962E),
  ),
  darkPremium(
    'Premium',
    summary: 'Escuro com ciano',
    icon: Icons.auto_awesome,
    accent: Color(0xFF00A8E8),
  ),
  letterhead(
    'Timbrado',
    summary: 'Com logo da empresa',
    icon: Icons.business_outlined,
    accent: Color(0xFFD4AF37),
  ),
  executive(
    'Executive',
    summary: 'Alto padrão dourado',
    icon: Icons.workspace_premium_outlined,
    accent: Color(0xFFC5A059),
  );

  const QuotePdfBackgroundType(
    this.label, {
    required this.summary,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String summary;
  final IconData icon;
  final Color accent;
}
