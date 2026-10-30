import 'package:flutter/material.dart';

import '../../../core/widgets/module_page_header.dart';
import '../catalog_item_type.dart';
import '../utils/catalog_list_labels.dart';

/// Cabeçalho do Catálogo — instância do cabeçalho único dos módulos.
///
/// A contagem de itens saiu do título (regra das telas secundárias): o total
/// continua no cabeçalho da seção e no rodapé de paginação.
class CatalogPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const CatalogPageHeader({
    super.key,
    required this.title,
    required this.typeFilter,
    required this.onNewItem,
    this.showNewItemButton = true,
  });

  final String title;
  final CatalogItemType? typeFilter;
  final VoidCallback onNewItem;
  final bool showNewItemButton;

  @override
  Size get preferredSize =>
      const Size.fromHeight(ModulePageHeader.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return ModulePageHeader(
      eyebrow: 'COMERCIAL',
      title: title,
      backButtonKey: const Key('catalog_back_button'),
      // O rótulo vem da fonte única do módulo ("Novo pacote", "Novo item",
      // "Novo equipamento"). O cabeçalho ajusta a escala se a tela estreitar.
      actionLabel: showNewItemButton
          ? CatalogListLabels.newItemLabel(typeFilter)
          : null,
      actionKey: const Key('catalog_new_button'),
      onAction: onNewItem,
    );
  }
}
