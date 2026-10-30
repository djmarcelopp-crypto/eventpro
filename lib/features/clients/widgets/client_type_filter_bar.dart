import 'package:flutter/material.dart';

import '../../../core/widgets/module_filter_chip.dart';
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
    return ModuleFilterChip(
      label: label,
      selected: selected,
      onTap: onTap,
    );
  }
}
