import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_text_styles.dart';
import '../models/financial_activity_item.dart';
import '../models/financial_entry.dart';
import '../models/financial_entry_filters.dart';
import '../models/financial_entry_status.dart';
import '../models/financial_flow_kind.dart';
import '../models/financial_global_summary.dart';
import '../models/financial_period_comparison.dart';
import '../providers/financial_activity_provider.dart';
import '../providers/financial_categories_provider.dart';
import '../providers/financial_entries_provider.dart';
import '../providers/financial_entry_filters_provider.dart';
import '../providers/financial_filtered_entries_provider.dart';
import '../providers/financial_period_comparison_provider.dart';
import '../providers/financial_period_summary_provider.dart';
import '../providers/financial_receipts_provider.dart';
import '../utils/financial_display_formatter.dart';
import 'financial_activity_panel.dart';
import 'financial_empty_state.dart';
import 'financial_entry_list_item.dart';
import 'financial_palette.dart';
import 'financial_report_panel.dart';
import 'financial_summary_cards.dart';

/// FINANCEIRO — composição MOBILE.
///
/// A composição de desktop (quatro indicadores lado a lado, faixa de filtros em
/// quatro selects, relatórios com dois gráficos e a tabela de lançamentos)
/// empilhada em 430px empurrava os lançamentos para a terceira tela e espremia
/// os gráficos. Aqui a MESMA informação é reorganizada por prioridade de uso:
///
///   1. indicadores em 2×2 (todos os quatro, acionáveis como no desktop);
///   2. filtros compactos (De/Até e tipo/status, com as mesmas chaves);
///   3. últimos lançamentos e atividades — o motivo de abrir a tela;
///   4. relatórios completos (presets, período, categorias e evolução).
///
/// Somente apresentação: nenhum provider, cálculo, rota ou regra é criado ou
/// alterado. O relatório continua sendo o mesmo widget aprovado.
class FinancialMobileView extends ConsumerWidget {
  const FinancialMobileView({
    super.key,
    required this.onNewEntry,
    required this.onOpenCategories,
    required this.onOpenInvoices,
    required this.onOpenReceipts,
    required this.onIndicatorTap,
    required this.onKindChanged,
    required this.onStatusChanged,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onClearFilters,
    required this.onEntryTap,
    required this.onActivityTap,
    required this.categoryNameFor,
    required this.quoteLabelFor,
  });

  static const double breakpoint = 700.0;

  static const double _hPad = 18.0;

  final VoidCallback onNewEntry;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenReceipts;
  final ValueChanged<FinancialSummaryIndicator> onIndicatorTap;
  final ValueChanged<FinancialFlowKind?> onKindChanged;
  final ValueChanged<FinancialEntryStatus?> onStatusChanged;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onClearFilters;
  final ValueChanged<FinancialEntry> onEntryTap;
  final ValueChanged<FinancialActivityItem> onActivityTap;
  final String? Function(FinancialEntry entry) categoryNameFor;
  final String? Function(FinancialEntry entry) quoteLabelFor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(financialFilteredEntriesProvider);
    final summaryAsync = ref.watch(financialPeriodSummaryProvider);
    final comparisonAsync = ref.watch(financialPeriodComparisonProvider);
    final activityAsync = ref.watch(financialActivityProvider);
    final filters = ref.watch(financialEntryFiltersProvider);
    final totalEntries = ref.watch(financialEntriesProvider).value?.length ?? 0;
    // Mantém as categorias quentes para os rótulos dos lançamentos.
    ref.watch(financialCategoriesProvider);
    // Recibos já emitidos continuam disponíveis no detalhe do lançamento; o
    // painel abaixo apenas garante que o provider siga observado nesta
    // composição, como no desktop.
    ref.watch(financialReceiptsProvider);

    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final entries = entriesAsync.asData?.value ?? const <FinancialEntry>[];
    final summary = summaryAsync.value ?? FinancialGlobalSummary.empty;

    return ListView(
      key: const Key('financial_scroll'),
      padding: EdgeInsets.fromLTRB(_hPad, 14, _hPad, 26 + bottomInset),
      children: [
        _MobileHeader(
          totalEntries: totalEntries,
          onNewEntry: onNewEntry,
          onOpenCategories: onOpenCategories,
          onOpenInvoices: onOpenInvoices,
          onOpenReceipts: onOpenReceipts,
        ),
        const SizedBox(height: 14),
        _KpiGrid(
          summary: summary,
          comparison: comparisonAsync.value,
          onIndicatorTap: onIndicatorTap,
        ),
        const SizedBox(height: 14),
        _CompactFilters(
          filters: filters,
          onKindChanged: onKindChanged,
          onStatusChanged: onStatusChanged,
          onPickStart: onPickStart,
          onPickEnd: onPickEnd,
          onClear: onClearFilters,
        ),
        const SizedBox(height: 18),
        _SectionTitle(
          'ÚLTIMOS LANÇAMENTOS',
          trailing: entries.length == 1
              ? '1 registro'
              : '${entries.length} registros',
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          FinancialEmptyState(
            hasActiveFilters: filters.hasActiveFilters,
            onClearFilters: onClearFilters,
          )
        else
          Column(
            key: const Key('financial_entry_list'),
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                KeyedSubtree(
                  key: Key('financial_entry_item_${entries[i].id}'),
                  child: FinancialEntryListItem(
                    entry: entries[i],
                    categoryName: categoryNameFor(entries[i]),
                    quoteLabel: quoteLabelFor(entries[i]),
                    onTap: () => onEntryTap(entries[i]),
                  ),
                ),
              ],
            ],
          ),
        const SizedBox(height: 20),
        FinancialActivityPanel(
          items: activityAsync.value ?? const <FinancialActivityItem>[],
          onActivityTap: onActivityTap,
        ),
        const SizedBox(height: 20),
        // Relatórios completos no rodapé: os mesmos presets, o mesmo período e
        // os mesmos dois gráficos, agora com largura inteira em vez de
        // espremidos entre os indicadores e a lista.
        const FinancialReportPanel(),
      ],
    );
  }
}

class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.totalEntries,
    required this.onNewEntry,
    required this.onOpenCategories,
    required this.onOpenInvoices,
    required this.onOpenReceipts,
  });

  final int totalEntries;
  final VoidCallback onNewEntry;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenInvoices;
  final VoidCallback onOpenReceipts;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'PAINEL',
                    style: AppTextStyles.caption.copyWith(
                      color: FinancialPalette.gold,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Financeiro',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                      color: FinancialPalette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    totalEntries == 1
                        ? '1 lançamento'
                        : '$totalEntries lançamentos',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 10.5,
                      color: FinancialPalette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              button: true,
              label: 'Nova movimentação',
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  key: const Key('financial_new_entry_button'),
                  customBorder: const CircleBorder(),
                  onTap: onNewEntry,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: FinancialPalette.gold.withValues(alpha: 0.10),
                      border: Border.all(
                        color: FinancialPalette.gold.withValues(alpha: 0.55),
                      ),
                    ),
                    child: const Icon(
                      Icons.add,
                      size: 20,
                      color: FinancialPalette.gold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _GhostAction(
              actionKey: const Key('financial_categories_button'),
              icon: Icons.category_outlined,
              label: 'Categorias',
              onPressed: onOpenCategories,
            ),
            const SizedBox(width: 8),
            _GhostAction(
              actionKey: const Key('financial_invoices_button'),
              icon: Icons.receipt_long_outlined,
              label: 'Faturamento',
              onPressed: onOpenInvoices,
            ),
            const SizedBox(width: 8),
            _GhostAction(
              actionKey: const Key('financial_receipts_button'),
              icon: Icons.request_quote_outlined,
              label: 'Recibos',
              onPressed: onOpenReceipts,
            ),
          ],
        ),
      ],
    );
  }
}

/// Ação secundária em pílula: ícone + rótulo de 10px, no lugar do quadrado
/// solto de ícone do cabeçalho de desktop (que não identifica a ação no toque).
class _GhostAction extends StatelessWidget {
  const _GhostAction({
    required this.actionKey,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Key actionKey;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled
        ? FinancialPalette.textPrimary
        : FinancialPalette.textTertiary;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: actionKey,
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: FinancialPalette.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: FinancialPalette.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: enabled ? FinancialPalette.gold : color,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: color,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quatro indicadores em 2×2 — cada cartão mantém a ação de filtro do desktop
/// (receitas, despesas, saldo e pendentes) e a comparação com o período
/// anterior.
class _KpiGrid extends StatelessWidget {
  const _KpiGrid({
    required this.summary,
    required this.comparison,
    required this.onIndicatorTap,
  });

  final FinancialGlobalSummary summary;
  final FinancialPeriodComparison? comparison;
  final ValueChanged<FinancialSummaryIndicator> onIndicatorTap;

  @override
  Widget build(BuildContext context) {
    final balanceIsPositive = summary.balanceCents >= 0;
    final cards = <Widget>[
      _KpiCard(
        cardKey: const Key('financial_summary_income'),
        label: 'Receitas',
        value: FinancialDisplayFormatter.money(summary.totalIncomeCents),
        color: FinancialPalette.income,
        percent: comparison?.income.percentChange,
        isUp: comparison?.income.isUp ?? false,
        onTap: () => onIndicatorTap(FinancialSummaryIndicator.income),
      ),
      _KpiCard(
        cardKey: const Key('financial_summary_expense'),
        label: 'Despesas',
        value: FinancialDisplayFormatter.money(summary.totalExpenseCents),
        color: FinancialPalette.expense,
        percent: comparison?.expense.percentChange,
        isUp: comparison?.expense.isUp ?? false,
        onTap: () => onIndicatorTap(FinancialSummaryIndicator.expense),
      ),
      _KpiCard(
        cardKey: const Key('financial_summary_balance'),
        label: 'Saldo',
        value: FinancialDisplayFormatter.money(summary.balanceCents),
        color: balanceIsPositive
            ? FinancialPalette.gold
            : FinancialPalette.expense,
        percent: comparison?.balance.percentChange,
        isUp: comparison?.balance.isUp ?? false,
        onTap: () => onIndicatorTap(FinancialSummaryIndicator.balance),
      ),
      _KpiCard(
        cardKey: const Key('financial_summary_pending'),
        label: 'Pendentes',
        value: FinancialDisplayFormatter.money(summary.pendingCents),
        color: FinancialPalette.pending,
        percent: comparison?.pending.percentChange,
        isUp: comparison?.pending.isUp ?? false,
        onTap: () => onIndicatorTap(FinancialSummaryIndicator.pending),
      ),
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 10),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 10),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.cardKey,
    required this.label,
    required this.value,
    required this.color,
    required this.percent,
    required this.isUp,
    required this.onTap,
  });

  final Key cardKey;
  final String label;
  final String value;
  final Color color;
  final double? percent;
  final bool isUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasBase = percent != null;
    final deltaColor = !hasBase
        ? FinancialPalette.textTertiary
        : isUp
        ? FinancialPalette.income
        : FinancialPalette.expense;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          decoration: BoxDecoration(
            color: FinancialPalette.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: FinancialPalette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: FinancialPalette.textSecondary,
                        fontSize: 8.6,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 15,
                    color: FinancialPalette.gold.withValues(alpha: 0.6),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AppTextStyles.headlineMedium.copyWith(
                    color: color,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (hasBase) ...[
                    Icon(
                      isUp
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 10,
                      color: deltaColor,
                    ),
                    const SizedBox(width: 1),
                    Text(
                      '${percent! >= 0 ? '+' : ''}'
                      '${percent!.toStringAsFixed(1).replaceAll('.', ',')}%',
                      style: AppTextStyles.caption.copyWith(
                        color: deltaColor,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else
                    Text(
                      '—',
                      style: AppTextStyles.caption.copyWith(
                        color: FinancialPalette.textTertiary,
                        fontSize: 9.5,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filtros em duas linhas curtas, com as MESMAS chaves e callbacks da barra de
/// desktop. Os quatro selects em uma faixa única viravam quatro linhas em
/// 430px e consumiam quase um terço da tela.
class _CompactFilters extends StatelessWidget {
  const _CompactFilters({
    required this.filters,
    required this.onKindChanged,
    required this.onStatusChanged,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onClear,
  });

  final FinancialEntryFilters filters;
  final ValueChanged<FinancialFlowKind?> onKindChanged;
  final ValueChanged<FinancialEntryStatus?> onStatusChanged;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _PeriodButton(
                buttonKey: const Key('financial_filter_period_start'),
                prefix: 'De',
                value: filters.periodStart,
                onTap: onPickStart,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PeriodButton(
                buttonKey: const Key('financial_filter_period_end'),
                prefix: 'Até',
                value: filters.periodEnd,
                onTap: onPickEnd,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _DropdownShell<FinancialFlowKind?>(
                shellKey: const Key('financial_filter_kind'),
                value: filters.kind,
                placeholder: 'Todos os tipos',
                active: filters.kind != null,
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
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DropdownShell<FinancialEntryStatus?>(
                shellKey: const Key('financial_filter_status'),
                value: filters.status,
                placeholder: 'Todos os status',
                active: filters.status != null,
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
            ),
            if (filters.hasActiveFilters) ...[
              const SizedBox(width: 6),
              IconButton(
                key: const Key('financial_filter_clear'),
                onPressed: onClear,
                tooltip: 'Limpar filtros',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 34,
                  height: 34,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.filter_alt_off_outlined,
                  size: 17,
                  color: FinancialPalette.gold,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.buttonKey,
    required this.prefix,
    required this.value,
    required this.onTap,
  });

  final Key buttonKey;
  final String prefix;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = value != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: FinancialPalette.card,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? FinancialPalette.gold.withValues(alpha: 0.5)
                  : FinancialPalette.border,
            ),
          ),
          child: Row(
            children: [
              Text(
                '$prefix ',
                style: AppTextStyles.caption.copyWith(
                  color: FinancialPalette.textTertiary,
                  fontSize: 11.5,
                ),
              ),
              Expanded(
                child: Text(
                  value == null
                      ? 'Início'
                      : FinancialDisplayFormatter.civilDate(value!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: active
                        ? FinancialPalette.textPrimary
                        : FinancialPalette.textSecondary,
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 15,
                color: FinancialPalette.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DropdownShell<T> extends StatelessWidget {
  const _DropdownShell({
    required this.shellKey,
    required this.value,
    required this.placeholder,
    required this.active,
    required this.items,
    required this.onChanged,
  });

  final Key shellKey;
  final T value;
  final String placeholder;
  final bool active;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: shellKey,
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: FinancialPalette.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: active
              ? FinancialPalette.gold.withValues(alpha: 0.5)
              : FinancialPalette.border,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isDense: true,
          isExpanded: true,
          dropdownColor: FinancialPalette.cardRaised,
          borderRadius: BorderRadius.circular(10),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 15,
            color: FinancialPalette.textSecondary,
          ),
          style: AppTextStyles.caption.copyWith(
            color: FinancialPalette.textPrimary,
            fontSize: 11.5,
          ),
          hint: Text(
            placeholder,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 11.5,
            ),
          ),
          items: items,
          onChanged: (next) => onChanged(next as T),
        ),
      ),
    );
  }
}

/// Barra dourada + título em caixa alta, o mesmo acabamento dos painéis.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});

  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 13,
          decoration: BoxDecoration(
            color: FinancialPalette.gold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.gold,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textTertiary,
              fontSize: 10,
            ),
          ),
      ],
    );
  }
}
