import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Pílula de filtro ÚNICA das telas de módulo.
///
/// O `FilterChip` do Material 3 resolvia o rótulo com a cor do
/// `colorScheme.onSurfaceVariant` mesmo quando o `labelStyle` definia outra —
/// na prática os filtros de Catálogo/Clientes/Orçamentos apareciam com texto
/// quase preto sobre chip escuro, ilegível a 45+. Esta pílula desenha o fundo,
/// o filete e o rótulo explicitamente, com contraste garantido.
class ModuleFilterChip extends StatelessWidget {
  const ModuleFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  static const double _height = 34;

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.primary;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_height / 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(_height / 2),
        child: Container(
          height: _height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_height / 2),
            color: selected
                ? gold.withValues(alpha: 0.14)
                : AppColors.surface,
            border: Border.all(
              color: selected ? gold.withValues(alpha: 0.72) : AppColors.border,
            ),
          ),
          // `widthFactor`/`heightFactor` mantêm a pílula do tamanho do rótulo:
          // um `alignment` no Container faria cada chip ocupar a linha inteira
          // dentro do `Wrap`.
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? gold : AppColors.secondaryText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
