import 'package:flutter/material.dart';

import '../../../core/widgets/module_filter_chip.dart';
import '../models/quote_status.dart';

/// Status filter used by the quotes list: Todos + each quote status as a
/// premium chip row, mirroring the type filter of the other modules.
class QuotesStatusFilterBar extends StatelessWidget {
  const QuotesStatusFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final QuoteStatus? selected;
  final ValueChanged<QuoteStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _StatusChip(
          key: const Key('quotes_filter_all'),
          label: 'Todos',
          selected: selected == null,
          onTap: () => onChanged(null),
        ),
        for (final status in QuoteStatus.values)
          _StatusChip(
            key: Key('quotes_filter_${status.name}'),
            label: status.label,
            selected: selected == status,
            onTap: () => onChanged(status),
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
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
