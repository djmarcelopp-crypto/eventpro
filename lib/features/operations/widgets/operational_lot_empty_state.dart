import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/feedback/app_empty_state.dart';

/// Premium empty state of the OPERAÇÕES DOS EVENTOS screen following
/// `AppEmptyState`: no operations yet or no operations matching the active
/// filters.
class OperationalLotEmptyState extends StatelessWidget {
  const OperationalLotEmptyState({
    super.key,
    required this.onNewLot,
    this.hasActiveFilters = false,
    this.onClearFilters,
  });

  final VoidCallback onNewLot;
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
        title: 'Nenhuma operação corresponde aos filtros',
        message: 'Ajuste ou limpe os filtros para ver mais operações.',
        primaryActionLabel: 'Limpar filtros',
        primaryActionKey: const Key('operational_lots_clear_filters_button'),
        onPrimaryAction: onClearFilters,
      );
    }

    return AppEmptyState(
      iconWidget: const AppIcon(
        AppIconGlyph.operations,
        size: 48,
        color: AppColors.primary,
      ),
      title: 'OPERAÇÕES DOS EVENTOS',
      message: 'Nenhuma operação de evento criada.',
      primaryActionLabel: '+ NOVA OPERAÇÃO',
      primaryActionKey: const Key('operational_lots_empty_new_button'),
      onPrimaryAction: onNewLot,
    );
  }
}
