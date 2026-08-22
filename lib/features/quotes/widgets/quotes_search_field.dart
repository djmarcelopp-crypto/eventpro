import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Search field used by the quotes list, mirroring the approved reference
/// pattern of the other modules: full width, gold search icon and a clear
/// action while there is text.
class QuotesSearchField extends StatefulWidget {
  const QuotesSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<QuotesSearchField> createState() => _QuotesSearchFieldState();
}

class _QuotesSearchFieldState extends State<QuotesSearchField> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        return TextField(
          key: const Key('quotes_search_field'),
          controller: widget.controller,
          onChanged: widget.onChanged,
          style: AppTextStyles.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Buscar por cliente, evento ou número...',
            hintStyle: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
            prefixIcon: const Icon(Icons.search, color: AppColors.primary),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    key: const Key('quotes_search_clear'),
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
