import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../models/team_filters.dart';
import '../models/team_member_status.dart';
import '../models/team_role.dart';

class TeamFiltersBar extends StatefulWidget {
  const TeamFiltersBar({
    super.key,
    required this.filters,
    required this.roles,
    required this.onRoleChanged,
    required this.onStatusChanged,
    required this.onNameQueryChanged,
    required this.onClear,
  });

  final TeamFilters filters;
  final List<TeamRole> roles;
  final ValueChanged<String?> onRoleChanged;
  final ValueChanged<TeamMemberStatus?> onStatusChanged;
  final ValueChanged<String> onNameQueryChanged;
  final VoidCallback onClear;

  @override
  State<TeamFiltersBar> createState() => _TeamFiltersBarState();
}

class _TeamFiltersBarState extends State<TeamFiltersBar> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.filters.nameQuery);
  }

  @override
  void didUpdateWidget(covariant TeamFiltersBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filters.nameQuery != _nameController.text &&
        widget.filters.nameQuery != oldWidget.filters.nameQuery) {
      _nameController.text = widget.filters.nameQuery;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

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
                key: const Key('team_filter_search'),
                label: 'Buscar colaborador',
                controller: _nameController,
                onChanged: widget.onNameQueryChanged,
                prefixIcon: const AppIcon(
                  AppIconGlyph.search,
                  size: 18,
                  color: AppColors.white,
                ),
              );
              final roleDropdown = DropdownButtonFormField<String?>(
                key: const Key('team_filter_role'),
                initialValue: filters.roleId,
                decoration: const InputDecoration(labelText: 'Função'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Todas'),
                  ),
                  for (final role in widget.roles)
                    DropdownMenuItem(value: role.id, child: Text(role.name)),
                ],
                onChanged: widget.onRoleChanged,
              );
              final statusDropdown = DropdownButtonFormField<TeamMemberStatus?>(
                key: const Key('team_filter_status'),
                initialValue: filters.status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: [
                  const DropdownMenuItem<TeamMemberStatus?>(
                    value: null,
                    child: Text('Todos'),
                  ),
                  for (final status in TeamMemberStatus.values)
                    DropdownMenuItem(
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
                    Expanded(flex: 2, child: roleDropdown),
                    const SizedBox(width: 12),
                    Expanded(flex: 2, child: statusDropdown),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  searchField,
                  const SizedBox(height: 12),
                  roleDropdown,
                  const SizedBox(height: 12),
                  statusDropdown,
                ],
              );
            },
          ),
          if (filters.hasActiveFilters) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('team_filter_clear'),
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
