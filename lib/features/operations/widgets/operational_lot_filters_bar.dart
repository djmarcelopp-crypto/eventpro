import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../models/operational_lot_filters.dart';
import '../models/operational_lot_status.dart';

/// Premium filter bar for the LOTES OPERACIONAIS screen, visually consistent
/// with `EquipmentFiltersBar`/`TeamFiltersBar`.
///
/// The search only matches the fields the lot entity snapshots (handled by
/// `filteredOperationalLotsProvider`); the repository is never touched here.
class OperationalLotFiltersBar extends StatefulWidget {
  const OperationalLotFiltersBar({
    super.key,
    required this.filters,
    required this.query,
    required this.onStatusChanged,
    required this.onQueryChanged,
    required this.onClear,
  });

  final OperationalLotFilters filters;
  final String query;
  final ValueChanged<OperationalLotStatus?> onStatusChanged;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClear;

  @override
  State<OperationalLotFiltersBar> createState() =>
      _OperationalLotFiltersBarState();
}

class _OperationalLotFiltersBarState extends State<OperationalLotFiltersBar> {
  late final TextEditingController _queryController;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant OperationalLotFiltersBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != _queryController.text &&
        widget.query != oldWidget.query) {
      _queryController.text = widget.query;
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      widget.filters.isFiltering || widget.query.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final filters = widget.filters;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const AppIcon(
                  AppIconGlyph.filter,
                  size: 15,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Filtros',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final searchField = AppTextField(
                key: const Key('operational_lots_filter_search'),
                label: 'Buscar operação (número, evento, cliente, local)',
                controller: _queryController,
                onChanged: widget.onQueryChanged,
                prefixIcon: const AppIcon(
                  AppIconGlyph.search,
                  size: 18,
                  color: AppColors.white,
                ),
              );
              final statusField =
                  DropdownButtonFormField<OperationalLotStatus?>(
                    key: const Key('operational_lots_filter_status'),
                    initialValue: filters.status,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      const DropdownMenuItem<OperationalLotStatus?>(
                        value: null,
                        child: Text('Todos'),
                      ),
                      for (final status in OperationalLotStatus.values)
                        DropdownMenuItem<OperationalLotStatus?>(
                          value: status,
                          child: Text(status.label),
                        ),
                    ],
                    onChanged: widget.onStatusChanged,
                  );

              if (constraints.maxWidth >= 700) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: searchField),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: statusField),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  searchField,
                  const SizedBox(height: 12),
                  statusField,
                ],
              );
            },
          ),
          if (_hasActiveFilters) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('operational_lots_filters_clear'),
                onPressed: widget.onClear,
                child: Text(
                  'Limpar filtros',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
