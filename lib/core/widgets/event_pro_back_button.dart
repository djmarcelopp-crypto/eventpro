import 'package:flutter/material.dart';

/// Padrão oficial de navegação de retorno do EventPRO (PLAY 024).
///
/// Chevron discreto (←) no canto superior esquerdo das telas internas, sem
/// texto "Voltar", com hover dourado. Reutilizado por todas as telas que
/// precisam de navegação de retorno ao invés da NavigationRail.
///
/// Regras (PLAY 024 §1):
/// - mesmo tamanho, espaçamento e animação das demais telas do sistema;
/// - hover dourado (affordance discreto);
/// - sem rótulo textual;
/// - clique aciona [onBack] (por padrão, retorna às Operações/Dashboard).
class EventProBackButton extends StatelessWidget {
  const EventProBackButton({
    super.key,
    required this.onBack,
  });

  /// Callback disparado no clique. Na Agenda, retorna às Operações
  /// (Dashboard).
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant.withValues(
      alpha: 0.72,
    );
    final gold = const Color(0xFFD4AF37);
    return IconButton(
      icon: const Icon(Icons.chevron_left),
      tooltip: 'Voltar',
      visualDensity: VisualDensity.compact,
      iconSize: 22,
      onPressed: onBack,
      style: IconButton.styleFrom(
        minimumSize: const Size(32, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: muted,
        // Hover dourado — affordance discreto, nunca competitivo.
        hoverColor: gold.withValues(alpha: 0.16),
        highlightColor: gold.withValues(alpha: 0.08),
      ),
    );
  }
}
