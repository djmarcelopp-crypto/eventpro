import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../client_type.dart';

/// Type filter used by the clients list: Todos / Pessoa Física / Pessoa Jurídica.
class ClientTypeFilterBar extends StatelessWidget {
  const ClientTypeFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final ClientType? selected;
  final ValueChanged<ClientType?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _TypeChip(
          key: const Key('client_filter_all'),
          label: 'Todos',
          selected: selected == null,
          onTap: () => onChanged(null),
        ),
        _TypeChip(
          key: const Key('client_filter_individual'),
          label: 'Pessoa Física',
          selected: selected == ClientType.individual,
          onTap: () => onChanged(ClientType.individual),
        ),
        _TypeChip(
          key: const Key('client_filter_company'),
          label: 'Pessoa Jurídica',
          selected: selected == ClientType.company,
          onTap: () => onChanged(ClientType.company),
        ),
      ],
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: AppColors.primary.withValues(alpha: 0.22),
      backgroundColor: AppColors.surfaceVariant,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      labelStyle: AppTextStyles.bodyMedium.copyWith(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? AppColors.primary : AppColors.secondaryText,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    );
  }
}
