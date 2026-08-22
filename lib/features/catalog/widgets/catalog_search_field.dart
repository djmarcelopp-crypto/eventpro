import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Search field used by the catalog list, with the full placeholder from the
/// approved reference: "Buscar pacote, equipamento ou serviço...".
class CatalogSearchField extends StatefulWidget {
  const CatalogSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<CatalogSearchField> createState() => _CatalogSearchFieldState();
}

class _CatalogSearchFieldState extends State<CatalogSearchField> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        return TextField(
          key: const Key('catalog_search_field'),
          controller: widget.controller,
          onChanged: widget.onChanged,
          style: AppTextStyles.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Buscar pacote, equipamento ou serviço...',
            hintStyle: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
            prefixIcon: const Icon(Icons.search, color: AppColors.primary),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('catalog_search_clear'),
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: AppColors.secondaryText,
                    ),
                    tooltip: 'Limpar busca',
                    onPressed: () {
                      widget.controller.clear();
                      widget.onChanged('');
                    },
                  ),
          ),
        );
      },
    );
  }
}
