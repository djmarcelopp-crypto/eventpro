import 'package:flutter/material.dart';

import '../../../core/widgets/feedback/module_empty_state.dart';

/// Estado vazio do Catálogo — composição única dos módulos.
///
/// O desenho genérico de placeholder que existia aqui saiu: um módulo vazio
/// não precisa de ilustração, precisa do próximo passo.
class CatalogEmptyState extends StatelessWidget {
  const CatalogEmptyState({super.key, required this.onNewItem});

  final VoidCallback onNewItem;

  @override
  Widget build(BuildContext context) {
    return ModuleEmptyState(
      key: const Key('catalog_empty_state'),
      icon: Icons.inventory_2_outlined,
      title: 'Nenhum item no catálogo',
      message: 'Cadastre equipamentos e serviços para usar nos orçamentos.',
      actionLabel: 'Novo item',
      actionKey: const Key('catalog_new_item_button'),
      onAction: onNewItem,
    );
  }
}
