import 'package:flutter/material.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_entry_filters.dart';
import '../models/financial_entry_status.dart';
import '../models/financial_flow_kind.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_palette.dart';

/// Filter row of the Financeiro panel, following the approved reference:
/// a single horizontal strip of select-style controls (period start, period
/// end, type, status).
///
/// Keeps every existing key and callback, so behaviour is unchanged — only the
/// presentation moves from chips to the reference's compact selects.
class FinancialFiltersBar extends StatelessWidget {
  const FinancialFiltersBar({
    super.key,
    required this.filters,
    required this.onKindChanged,
    required this.onStatusChanged,
    required this.onPeriodStartTap,
    required this.onPeriodEndTap,
    required this.onClear,
  });

  final FinancialEntryFilters filters;
  final ValueChanged<FinancialFlowKind?> onKindChanged;
  final ValueChanged<FinancialEntryStatus?> onStatusChanged;
  final VoidCallback onPeriodStartTap;
  final VoidCallback onPeriodEndTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _SelectShell(
          key: const Key('financial_filter_period_start'),
          active: filters.periodStart != null,
          onTap: onPeriodStartTap,
          child: _SelectLabel(
            prefix: 'De',
            value: filters.periodStart == null
                ? null
                : FinancialDisplayFormatter.civilDate(filters.periodStart!),
            placeholder: 'Início',
          ),
        ),
        _SelectShell(
          key: const Key('financial_filter_period_end'),
          active: filters.periodEnd != null,
          onTap: onPeriodEndTap,
          child: _SelectLabel(
            prefix: 'Até',
            value: filters.periodEnd == null
                ? null
                : FinancialDisplayFormatter.civilDate(filters.periodEnd!),
            placeholder: 'Fim',
          ),
        ),
        _DropdownShell<FinancialFlowKind?>(
          key: const Key('financial_filter_kind'),
          value: filters.kind,
          active: filters.kind != null,
          placeholder: 'Todos os tipos',
          items: [
            const DropdownMenuItem<FinancialFlowKind?>(
              value: null,
              child: Text('Todos os tipos'),
            ),
            for (final kind in FinancialFlowKind.values)
              DropdownMenuItem<FinancialFlowKind?>(
                value: kind,
                child: Text(kind.label),
              ),
          ],
          onChanged: onKindChanged,
        ),
        _DropdownShell<FinancialEntryStatus?>(
          key: const Key('financial_filter_status'),
          value: filters.status,
          active: filters.status != null,
          placeholder: 'Todos os status',
          items: [
            const DropdownMenuItem<FinancialEntryStatus?>(
              value: null,
              child: Text('Todos os status'),
            ),
            for (final status in FinancialEntryStatus.values)
              DropdownMenuItem<FinancialEntryStatus?>(
                value: status,
                child: Text(status.label),
              ),
          ],
          onChanged: onStatusChanged,
        ),
        if (filters.hasActiveFilters)
          TextButton.icon(
            key: const Key('financial_filter_clear'),
            onPressed: onClear,
            style: TextButton.styleFrom(
              foregroundColor: FinancialPalette.gold,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
            label: Text(
              'Limpar',
              style: AppTextStyles.caption.copyWith(
                color: FinancialPalette.gold,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

/// Border + background shared by both select flavours.
class _ShellDecoration {
  static BoxDecoration build({required bool active}) {
    return BoxDecoration(
      color: FinancialPalette.card,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: active
            ? FinancialPalette.gold.withValues(alpha: 0.55)
            : FinancialPalette.border,
      ),
    );
  }
}

class _SelectShell extends StatelessWidget {
  const _SelectShell({
    super.key,
    required this.child,
    required this.active,
    required this.onTap,
  });

  final Widget child;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: _ShellDecoration.build(active: active),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              child,
              const SizedBox(width: 8),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: FinancialPalette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectLabel extends StatelessWidget {
  const _SelectLabel({
    required this.prefix,
    required this.value,
    required this.placeholder,
  });

  final String prefix;
  final String? value;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$prefix ',
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textTertiary,
              fontSize: 12,
            ),
          ),
          TextSpan(
            text: value ?? placeholder,
            style: AppTextStyles.caption.copyWith(
              color: value == null
                  ? FinancialPalette.textSecondary
                  : FinancialPalette.textPrimary,
              fontSize: 12,
              fontWeight: value == null ? FontWeight.w400 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DropdownShell<T> extends StatelessWidget {
  const _DropdownShell({
    super.key,
    required this.value,
    required this.active,
    required this.placeholder,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final bool active;
  final String placeholder;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 2, 8, 2),
      decoration: _ShellDecoration.build(active: active),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          dropdownColor: FinancialPalette.cardRaised,
          borderRadius: BorderRadius.circular(10),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: FinancialPalette.textSecondary,
          ),
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.textPrimary,
            fontSize: 12,
          ),
          hint: Text(
            placeholder,
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 12,
            ),
          ),
          items: items,
          onChanged: (next) => onChanged(next as T),
        ),
      ),
    );
  }
}
