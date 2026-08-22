import '../catalog_category.dart';
import '../catalog_item_type.dart';
import '../models/catalog_item.dart';
import 'catalog_quantity_parser.dart';

/// Display labels shared by the catalog list and item detail screens,
/// following the approved visual reference.
abstract class CatalogListLabels {
  /// Plural noun used by section titles and the pagination counter
  /// ("Mostrando 12 de 42 pacotes").
  static String pluralLabel(CatalogItemType? type) {
    return switch (type) {
      CatalogItemType.package => 'pacotes',
      CatalogItemType.equipment => 'equipamentos',
      CatalogItemType.service => 'serviços',
      null => 'itens',
    };
  }

  /// Singular noun used by the "Editar ..." action.
  static String singularLabel(CatalogItemType type) {
    return switch (type) {
      CatalogItemType.package => 'pacote',
      CatalogItemType.equipment => 'equipamento',
      CatalogItemType.service => 'serviço',
    };
  }

  /// "- Pacotes" breadcrumb label shown on the item detail header.
  static String breadcrumbLabel(CatalogItemType type) {
    final plural = pluralLabel(type);
    return '- ${plural[0].toUpperCase()}${plural.substring(1)}';
  }

  /// Section title shown above the list ("TODOS OS PACOTES").
  static String sectionTitle(CatalogItemType? type) {
    return 'TODOS OS ${pluralLabel(type)}'.toUpperCase();
  }

  /// Label of the "+ Novo ..." action, adapted to the active filter.
  static String newItemLabel(CatalogItemType? type) {
    return switch (type) {
      CatalogItemType.package => 'Novo pacote',
      CatalogItemType.equipment => 'Novo equipamento',
      CatalogItemType.service => 'Novo serviço',
      null => 'Novo item',
    };
  }

  /// Subtitle shown under the item name in the list row.
  static String rowSubtitle(CatalogItem item) {
    if (item.isPackage) {
      return packageCompositionSummary(item);
    }
    return '${item.type.label} • ${item.category.label}';
  }

  /// "N itens • M unidades" composition summary shown for packages.
  static String packageCompositionSummary(CatalogItem item) {
    final count = item.components.length;
    final total = item.components.fold<double>(
      0,
      (sum, component) => sum + component.quantityPerPackage,
    );
    final countText = count == 1 ? '1 item' : '$count itens';
    final totalText = CatalogQuantityParser.formatForInput(total);
    final unitText = total == 1 ? 'unidade' : 'unidades';
    return '$countText • $totalText $unitText';
  }
}
