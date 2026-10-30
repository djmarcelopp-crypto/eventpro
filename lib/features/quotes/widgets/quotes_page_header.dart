import 'package:flutter/material.dart';

import '../../../core/widgets/module_page_header.dart';

/// Cabeçalho de Orçamentos — instância do cabeçalho único dos módulos.
///
/// A contagem saiu do título; o total continua nos filtros e no rodapé de
/// paginação. O CTA do topo só aparece com a lista preenchida (lista vazia usa
/// o CTA único do estado vazio).
class QuotesPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const QuotesPageHeader({
    super.key,
    required this.title,
    required this.onBack,
    required this.onNewQuote,
    this.showNewQuoteButton = true,
    this.actions = const [],
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback onNewQuote;
  final bool showNewQuoteButton;

  /// Ações extras à direita (ícones do módulo), antes da pílula.
  final List<Widget> actions;

  @override
  Size get preferredSize =>
      const Size.fromHeight(ModulePageHeader.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ModulePageHeader(
      eyebrow: 'COMERCIAL',
      title: title,
      backButtonKey: const Key('quotes_back_button'),
      onBack: onBack,
      leadingActions: actions,
      actionLabel: showNewQuoteButton ? 'Novo orçamento' : null,
      actionKey: const Key('quotes_new_header_button'),
      onAction: onNewQuote,
    );
  }
}
