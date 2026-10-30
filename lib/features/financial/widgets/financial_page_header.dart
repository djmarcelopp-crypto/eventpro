import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/module_page_header.dart';

/// Cabeçalho do Financeiro — instância do cabeçalho único dos módulos.
///
/// O identificador é **FINANCEIRO**: é a área do produto, e o rótulo carrega
/// informação real (não é decoração repetida). A contagem saiu do título.
class FinancialPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const FinancialPageHeader({
    super.key,
    required this.onBack,
    required this.onNewEntry,
    this.showNewEntryButton = true,
    this.actions = const [],
  });

  final VoidCallback onBack;
  final VoidCallback onNewEntry;
  final bool showNewEntryButton;

  /// Ações extras à direita (ícones do módulo), antes da pílula.
  final List<Widget> actions;

  @override
  Size get preferredSize =>
      const Size.fromHeight(ModulePageHeader.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ModulePageHeader(
      eyebrow: 'FINANCEIRO',
      title: 'Financeiro',
      backButtonKey: const Key('financial_back_button'),
      onBack: onBack,
      leadingActions: actions,
      actionLabel: showNewEntryButton ? 'Nova movimentação' : null,
      actionKey: const Key('financial_new_entry_button'),
      onAction: onNewEntry,
    );
  }
}

/// Ação compacta e discreta do cabeçalho para entradas de documento/acesso.
/// Desabilitada (`onPressed` nulo) enquanto o destino não está implementado.
class FinancialHeaderIconAction extends StatelessWidget {
  const FinancialHeaderIconAction({
    super.key,
    required this.actionKey,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final Key actionKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled
        ? AppColors.white
        : AppColors.secondaryText.withValues(alpha: 0.45);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          key: actionKey,
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: enabled
                  ? AppColors.surfaceVariant.withValues(alpha: 0.6)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: enabled
                    ? AppColors.border
                    : AppColors.border.withValues(alpha: 0.6),
              ),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
        ),
      ),
    );
  }
}
