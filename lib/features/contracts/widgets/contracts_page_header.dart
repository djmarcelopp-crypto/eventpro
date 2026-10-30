import 'package:flutter/material.dart';

import '../../../core/widgets/module_page_header.dart';

/// Cabeçalho de Contratos — instância do cabeçalho único dos módulos.
///
/// O identificador é **JURÍDICO** (não COMERCIAL): Contratos pertence a outra
/// área do produto, e o rótulo é a informação, não decoração.
class ContractsPageHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const ContractsPageHeader({
    super.key,
    required this.onBack,
    this.actions = const [],
  });

  final VoidCallback onBack;

  /// Ações extras à direita (ícones do módulo).
  final List<Widget> actions;

  @override
  Size get preferredSize =>
      const Size.fromHeight(ModulePageHeader.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ModulePageHeader(
      eyebrow: 'JURÍDICO',
      title: 'Contratos',
      backButtonKey: const Key('contracts_back_button'),
      onBack: onBack,
      leadingActions: actions,
    );
  }
}
