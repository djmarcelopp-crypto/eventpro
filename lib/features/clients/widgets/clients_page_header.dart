import 'package:flutter/material.dart';

import '../../../core/widgets/module_page_header.dart';

/// Cabeçalho da tela de Clientes — instância do cabeçalho único dos módulos.
///
/// A composição (seta em caixa dourada, "COMERCIAL", título completo e a ação
/// "+ Novo cliente") vive em [ModulePageHeader]; aqui ficam apenas as chaves e
/// o texto deste módulo. A ação só aparece quando já existe cliente na lista —
/// com a lista vazia o CTA vive no estado vazio, como na referência.
class ClientsPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const ClientsPageHeader({
    super.key,
    required this.title,
    required this.onNewClient,
    this.showNewClientButton = true,
  });

  final String title;
  final VoidCallback onNewClient;
  final bool showNewClientButton;

  @override
  Size get preferredSize =>
      const Size.fromHeight(ModulePageHeader.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ModulePageHeader(
      eyebrow: 'COMERCIAL',
      title: title,
      backButtonKey: const Key('client_back_button'),
      actionLabel: showNewClientButton ? 'Novo cliente' : null,
      actionKey: const Key('client_new_button'),
      onAction: onNewClient,
    );
  }
}
