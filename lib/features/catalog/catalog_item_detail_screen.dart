import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'catalog_category.dart';
import 'catalog_item_type.dart';
import 'models/catalog_item.dart';
import 'providers/catalog_provider.dart';
import 'utils/catalog_list_labels.dart';
import 'utils/catalog_price_formatter.dart';
import 'widgets/catalog_item_image_view.dart';
import 'widgets/catalog_package_detail_components.dart';
import 'widgets/catalog_section_header.dart';

/// Default hero image shown on package details without a photo, extracted from
/// the approved visual reference (02_CATALOGO_PACOTES).
const String kCatalogPackageHeroAsset = 'assets/images/catalog_hero_reference.png';

class CatalogItemDetailScreen extends ConsumerStatefulWidget {
  const CatalogItemDetailScreen({
    super.key,
    required this.itemId,
  });

  final String itemId;

  @override
  ConsumerState<CatalogItemDetailScreen> createState() =>
      _CatalogItemDetailScreenState();
}

class _CatalogItemDetailScreenState
    extends ConsumerState<CatalogItemDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final items = ref.watch(catalogProvider);
    CatalogItem? item;
    for (final current in items) {
      if (current.id == widget.itemId) {
        item = current;
        break;
      }
    }

    if (item == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Voltar',
            onPressed: () => context.pop(),
          ),
          title: Text(
            'Item',
            style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
          ),
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.white,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Item não encontrado',
              style: AppTextStyles.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final resolvedItem = item;
    final description = resolvedItem.description?.trim();
    final hasDescription = description != null && description.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        automaticallyImplyLeading: false,
        titleSpacing: 24,
        title: InkWell(
          key: const Key('catalog_detail_back_to_list'),
          onTap: () => context.pop(),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              CatalogListLabels.breadcrumbLabel(resolvedItem.type),
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 24),
            child: Center(
              child: Text(
                'EVENTPRO',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.border,
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (resolvedItem.imageReference != null ||
                        resolvedItem.isPackage) ...[
                      LayoutBuilder(
                        builder: (context, heroConstraints) {
                          return _HeroImage(
                            imageReference: resolvedItem.imageReference,
                            isPackage: resolvedItem.isPackage,
                            width: heroConstraints.maxWidth,
                          );
                        },
                      ),
                      const SizedBox(height: 32),
                    ],
                    Text(
                      resolvedItem.name.toUpperCase(),
                      style: AppTextStyles.displayLarge.copyWith(fontSize: 34),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hasDescription
                          ? description
                          : '${resolvedItem.type.label} • ${resolvedItem.category.label}',
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: AppColors.secondaryText,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 36),
                    LayoutBuilder(
                      builder: (context, inner) {
                        final summary = _ItemSummaryColumn(
                          item: resolvedItem,
                        );
                        final facts = _ItemFactsColumn(
                          item: resolvedItem,
                          hasDescription: hasDescription,
                          description: description,
                          onEdit: () =>
                              context.push(AppRoutes.catalogEdit(widget.itemId)),
                        );

                        if (inner.maxWidth >= 720) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 6, child: summary),
                              const SizedBox(width: 40),
                              Expanded(flex: 4, child: facts),
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            summary,
                            const SizedBox(height: 36),
                            facts,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Hero image of the detail screen: the item photo when available, otherwise
/// the premium reference image for packages.
class _HeroImage extends StatelessWidget {
  const _HeroImage({
    required this.imageReference,
    required this.isPackage,
    required this.width,
  });

  final String? imageReference;
  final bool isPackage;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (imageReference != null) {
      return CatalogItemImageView(
        imageReference: imageReference,
        width: width,
        height: 280,
        borderRadius: 16,
      );
    }

    if (isPackage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Image.asset(
          kCatalogPackageHeroAsset,
          width: width,
          height: 280,
          fit: BoxFit.cover,
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

/// Left column of the detail layout: COMPOSIÇÃO for packages or basic
/// information for plain items, mirroring the approved reference.
class _ItemSummaryColumn extends StatelessWidget {
  const _ItemSummaryColumn({required this.item});

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    if (item.isPackage) {
      if (item.components.isNotEmpty) {
        return CatalogPackageDetailComponents(components: item.components);
      }
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CatalogSectionHeader(title: 'Informações'),
        const SizedBox(height: 12),
        Text(
          'Categoria: ${item.category.label}',
          style: AppTextStyles.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Unidade: ${item.unit}',
          style: AppTextStyles.bodyMedium,
        ),
      ],
    );
  }
}

/// Right column of the detail layout: DESCRIÇÃO, PREÇO DO PACOTE, status and
/// the golden edit action, mirroring the approved reference.
class _ItemFactsColumn extends StatelessWidget {
  const _ItemFactsColumn({
    required this.item,
    required this.hasDescription,
    required this.description,
    required this.onEdit,
  });

  final CatalogItem item;
  final bool hasDescription;
  final String? description;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final statusColor = item.active ? AppColors.success : AppColors.warning;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasDescription) ...[
          const CatalogSectionHeader(title: 'Descrição'),
          const SizedBox(height: 12),
          Text(
            description!,
            style: AppTextStyles.bodyMedium,
          ),
          const SizedBox(height: 28),
        ],
        CatalogSectionHeader(
          title: item.isPackage ? 'Preço do pacote' : 'Preço',
        ),
        const SizedBox(height: 12),
        Text(
          CatalogPriceFormatter.format(item.price),
          style: AppTextStyles.displayLarge.copyWith(
            fontSize: 32,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          item.active ? '• Ativo' : '• Inativo',
          style: AppTextStyles.caption.copyWith(
            color: statusColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          key: const Key('catalog_edit_button'),
          onPressed: onEdit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text('Editar ${CatalogListLabels.singularLabel(item.type)}'),
        ),
      ],
    );
  }
}
