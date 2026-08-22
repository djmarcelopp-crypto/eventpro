import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/feedback/app_empty_state.dart';

class EquipmentEmptyState extends StatelessWidget {
  const EquipmentEmptyState({
    super.key,
    required this.onNewEquipment,
    this.hasActiveFilters = false,
    this.onClearFilters,
  });

  final VoidCallback onNewEquipment;
  final bool hasActiveFilters;
  final VoidCallback? onClearFilters;

  @override
  Widget build(BuildContext context) {
    if (hasActiveFilters && onClearFilters != null) {
      return AppEmptyState(
        iconWidget: const AppIcon(
          AppIconGlyph.filter,
          size: 48,
          color: AppColors.primary,
        ),
        title: 'Nenhum equipamento corresponde aos filtros',
        message: 'Ajuste ou limpe os filtros para ver mais itens.',
        primaryActionLabel: 'Limpar filtros',
        primaryActionKey: const Key('equipment_clear_filters_button'),
        onPrimaryAction: onClearFilters,
      );
    }

    return AppEmptyState(
      iconWidget: const AppIcon(
        AppIconGlyph.box,
        size: 48,
        color: AppColors.primary,
      ),
      title: 'Nenhum equipamento cadastrado',
      message: 'Cadastre o inventário operacional da empresa.',
      primaryActionLabel: 'Novo equipamento',
      primaryActionKey: const Key('equipment_empty_new_button'),
      onPrimaryAction: onNewEquipment,
    );
  }
}
