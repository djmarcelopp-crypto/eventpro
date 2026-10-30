import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_date_field.dart';
import '../../core/widgets/module_reader/module_reader.dart';
import '../quotes/providers/quotes_provider.dart';
import 'financial_feedback.dart';
import 'models/financial_activity_item.dart';
import 'models/financial_entry.dart';
import 'models/financial_entry_status.dart';
import 'models/financial_flow_kind.dart';
import 'models/financial_global_summary.dart';
import 'models/financial_receipt.dart';
import 'providers/financial_activity_provider.dart';
import 'providers/financial_categories_provider.dart';
import 'providers/financial_entries_provider.dart';
import 'providers/financial_entry_filters_provider.dart';
import 'providers/financial_filtered_entries_provider.dart';
import 'providers/financial_period_comparison_provider.dart';
import 'providers/financial_period_summary_provider.dart';
import 'providers/financial_receipts_provider.dart';
import 'receipts/financial_receipt_issue_dialog.dart';
import 'widgets/financial_activity_panel.dart';
import 'widgets/financial_empty_state.dart';
import 'widgets/financial_entries_table.dart';
import 'widgets/financial_entry_list_item.dart';
import 'widgets/financial_entry_reader_panel.dart';
import 'widgets/financial_filters_bar.dart';
import 'widgets/financial_mobile_view.dart';
import 'widgets/financial_page_header.dart';
import 'widgets/financial_palette.dart';
import 'widgets/financial_report_panel.dart';
import 'widgets/financial_summary_cards.dart';

/// Financeiro — composição do painel aprovado.
///
/// Ordem vertical: indicadores, filtros, relatórios (com os dois gráficos) e a
/// faixa final com os últimos lançamentos em tabela e as últimas atividades.
/// Todo número exibido vem dos providers de dados existentes; esta tela apenas
/// apresenta.
class FinancialScreen extends ConsumerStatefulWidget {
  const FinancialScreen({super.key});

  static const double _horizontalPadding = 24;
  static const double _sectionGap = 18;

  /// Below this width the table becomes the card list, which reads better on
  /// narrow windows and keeps every action reachable.
  static const double _tableBreakpoint = 1000;

  @override
  ConsumerState<FinancialScreen> createState() => _FinancialScreenState();
}

class _FinancialScreenState extends ConsumerState<FinancialScreen> {
  // Aliases para manter as referências existentes no build.
  static const double _horizontalPadding = FinancialScreen._horizontalPadding;
  static const double _sectionGap = FinancialScreen._sectionGap;
  static const double _tableBreakpoint = FinancialScreen._tableBreakpoint;

  /// PADRÃO DE NAVEGAÇÃO DOS MÓDULOS — lançamento em leitura ampliada.
  String? _readerEntryId;

  void _openEntry(FinancialEntry entry) {
    if (ModuleReaderLayout.isWide(context)) {
      setState(() => _readerEntryId = entry.id);
      return;
    }
    context.push(AppRoutes.financialDetail(entry.id));
  }

  Future<void> _openNewEntry(BuildContext context) async {
    final created = await context.push<bool>(AppRoutes.financialNew);
    if (created == true && context.mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.entryCreated);
      });
    }
  }

  /// Atalho de recibo direto na linha da tabela: abre o recibo já emitido ou,
  /// quando ainda não existe, o formulário de emissão. Em ambos os casos usa o
  /// MESMO fluxo do detalhe do lançamento — nenhuma via paralela.
  Future<void> _openReceipt(
    BuildContext context,
    WidgetRef ref,
    FinancialEntry entry,
  ) async {
    final latest = ref
        .read(financialReceiptsProvider.notifier)
        .latestActiveForEntry(entry.id);
    if (latest != null) {
      context.push(
        AppRoutes.financialReceiptPreview(
          latest.id,
          copyNumber: latest.copyCount,
          issuedAt: latest.lastIssuedAt,
        ),
      );
      return;
    }

    final receipt = await showFinancialReceiptIssueDialog(
      context,
      entryId: entry.id,
    );
    if (receipt == null || !context.mounted) {
      return;
    }
    FinancialFeedbackPresenter.showSnackBar(FinancialFeedback.receiptIssued);
    context.push(
      AppRoutes.financialReceiptPreview(
        receipt.id,
        copyNumber: receipt.copyCount,
        issuedAt: receipt.lastIssuedAt,
      ),
    );
  }

  Future<void> _pickDate({
    required BuildContext context,
    required WidgetRef ref,
    required bool isStart,
  }) async {
    final filters = ref.read(financialEntryFiltersProvider);
    final initial = isStart
        ? (filters.periodStart ?? DateTime.now())
        : (filters.periodEnd ?? DateTime.now());
    final picked = await showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) {
      return;
    }
    final notifier = ref.read(financialEntryFiltersProvider.notifier);
    if (isStart) {
      notifier.setPeriod(start: picked, end: filters.periodEnd);
    } else {
      notifier.setPeriod(start: filters.periodStart, end: picked);
    }
  }

  String? _categoryName(WidgetRef ref, String categoryId) {
    return ref
        .read(financialCategoriesProvider)
        .value
        ?.where((category) => category.id == categoryId)
        .map((category) => category.name)
        .firstOrNull;
  }

  String? _quoteLabel(WidgetRef ref, String? quoteId) {
    if (quoteId == null) {
      return null;
    }
    final quote = ref.read(quotesProvider.notifier).findById(quoteId);
    if (quote == null) {
      return null;
    }
    final eventName = quote.eventSnapshot.name?.trim();
    if (eventName != null && eventName.isNotEmpty) {
      return '${quote.number} · $eventName';
    }
    return quote.number;
  }

  /// Turns a tapped indicator into the matching list filter.
  ///
  /// Income/expense narrow the flow, pending narrows the settlement state, and
  /// the balance clears both — because the balance is exactly income minus
  /// expense over every status, and no single status would represent it.
  void _onIndicatorTap(
    WidgetRef ref,
    FinancialSummaryIndicator indicator,
  ) {
    final notifier = ref.read(financialEntryFiltersProvider.notifier);
    switch (indicator) {
      case FinancialSummaryIndicator.income:
        notifier.applyIndicator(kind: FinancialFlowKind.income);
      case FinancialSummaryIndicator.expense:
        notifier.applyIndicator(kind: FinancialFlowKind.expense);
      case FinancialSummaryIndicator.pending:
        notifier.applyIndicator(status: FinancialEntryStatus.pending);
      case FinancialSummaryIndicator.balance:
        notifier.applyIndicator();
    }
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(financialFilteredEntriesProvider);
    // Cards describe the whole period; the table follows the full filter.
    final summaryAsync = ref.watch(financialPeriodSummaryProvider);
    // Só a existência de lançamentos decide se a ação do topo aparece: com a
    // lista vazia o CTA vive no estado vazio, como nas outras telas.
    final hasEntries =
        (ref.watch(financialEntriesProvider).value?.isNotEmpty) ?? false;
    final comparisonAsync = ref.watch(financialPeriodComparisonProvider);
    final activityAsync = ref.watch(financialActivityProvider);
    final filters = ref.watch(financialEntryFiltersProvider);
    final receipts = ref.watch(financialReceiptsProvider).value ??
        const <FinancialReceipt>[];
    final receiptEntryIds = {
      for (final receipt in receipts) receipt.entryId,
    };
    // Keep categories warm for table/list labels.
    ref.watch(financialCategoriesProvider);

    // Abaixo do breakpoint a tela usa a composição própria do celular: os
    // mesmos quatro indicadores, os mesmos filtros e o mesmo relatório, em
    // ordem de uso (indicadores → lançamentos → relatórios).
    final isMobile =
        MediaQuery.sizeOf(context).width < FinancialMobileView.breakpoint;

    return Scaffold(
      backgroundColor: FinancialPalette.background,
      // Cabeçalho ÚNICO dos módulos também no celular. No aparelho ele mostra
      // só seta, identificador, título e a ação principal; as três entradas
      // secundárias (categorias/faturamento/recibos) continuam no corpo como
      // pílulas rotuladas, que é onde o dedo alcança e o rótulo cabe.
      appBar: FinancialPageHeader(
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.dashboard);
          }
        },
        onNewEntry: () => _openNewEntry(context),
        // No celular, base vazia: o CTA vive no estado vazio (um só CTA
        // central). Na tela larga o botão do topo permanece, como sempre foi.
        showNewEntryButton: !isMobile || hasEntries,
        actions: isMobile
            ? const []
            : [
                FinancialHeaderIconAction(
                  actionKey: const Key('financial_categories_button'),
                  icon: Icons.category_outlined,
                  tooltip: 'Categorias',
                  onPressed: () => context.push(AppRoutes.financialCategories),
                ),
                FinancialHeaderIconAction(
                  actionKey: const Key('financial_invoices_button'),
                  icon: Icons.receipt_long_outlined,
                  tooltip: 'Faturamento',
                  onPressed: () => context.push(AppRoutes.invoices),
                ),
                FinancialHeaderIconAction(
                  actionKey: const Key('financial_receipts_button'),
                  icon: Icons.request_quote_outlined,
                  tooltip: 'Recibos emitidos',
                  onPressed: () => context.push(AppRoutes.financialReceipts),
                ),
              ],
      ),
      body: entriesAsync.when(
        data: (entries) {
          final summary = summaryAsync.value ?? FinancialGlobalSummary.empty;
          FinancialEntry? selectedEntry;
          for (final entry in entries) {
            if (entry.id == _readerEntryId) {
              selectedEntry = entry;
              break;
            }
          }
          if (isMobile) {
            return ModuleReaderLayout(
              list: FinancialMobileView(
              onOpenNewEntry: () => _openNewEntry(context),
              onOpenCategories: () =>
                  context.push(AppRoutes.financialCategories),
              onOpenInvoices: () => context.push(AppRoutes.invoices),
              onOpenReceipts: () => context.push(AppRoutes.financialReceipts),
              onIndicatorTap: (indicator) => _onIndicatorTap(ref, indicator),
              onKindChanged: (kind) => ref
                  .read(financialEntryFiltersProvider.notifier)
                  .setKind(kind),
              onStatusChanged: (status) => ref
                  .read(financialEntryFiltersProvider.notifier)
                  .setStatus(status),
              onPickStart: () =>
                  _pickDate(context: context, ref: ref, isStart: true),
              onPickEnd: () =>
                  _pickDate(context: context, ref: ref, isStart: false),
              onClearFilters: () =>
                  ref.read(financialEntryFiltersProvider.notifier).clear(),
              onEntryTap: (entry) => _openEntry(entry),
              onActivityTap: (item) =>
                  context.push(AppRoutes.financialDetail(item.entryId)),
              categoryNameFor: (entry) => _categoryName(ref, entry.categoryId),
              quoteLabelFor: (entry) => _quoteLabel(ref, entry.quoteId),
            ),
              detail: selectedEntry == null
                  ? null
                  : FinancialEntryReaderPanel(
                      entry: selectedEntry,
                      categoryName:
                          _categoryName(ref, selectedEntry.categoryId) ?? '—',
                      quoteLabel:
                          _quoteLabel(ref, selectedEntry.quoteId) ?? '',
                      onOpenDetail: () => context.push(
                        AppRoutes.financialDetail(selectedEntry!.id),
                      ),
                    ),
              placeholder: const ModuleReaderPlaceholder(
                message: 'Ficha ampliada do lançamento',
              ),
            );
          }
          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: FinancialPalette.pageGradient,
            ),
            child: CustomScrollView(
              key: const Key('financial_scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    _horizontalPadding,
                    18,
                    _horizontalPadding,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FinancialSummaryCards(
                          summary: summary,
                          comparison: comparisonAsync.value,
                          onIndicatorTap: (indicator) =>
                              _onIndicatorTap(ref, indicator),
                        ),
                        const SizedBox(height: _sectionGap),
                        FinancialFiltersBar(
                          filters: filters,
                          onKindChanged: (kind) => ref
                              .read(financialEntryFiltersProvider.notifier)
                              .setKind(kind),
                          onStatusChanged: (status) => ref
                              .read(financialEntryFiltersProvider.notifier)
                              .setStatus(status),
                          onPeriodStartTap: () => _pickDate(
                            context: context,
                            ref: ref,
                            isStart: true,
                          ),
                          onPeriodEndTap: () => _pickDate(
                            context: context,
                            ref: ref,
                            isStart: false,
                          ),
                          onClear: () => ref
                              .read(financialEntryFiltersProvider.notifier)
                              .clear(),
                        ),
                        const SizedBox(height: _sectionGap),
                        const FinancialReportPanel(),
                        const SizedBox(height: _sectionGap),
                        _BottomBand(
                          entries: entries,
                          filtersActive: filters.hasActiveFilters,
                          categoryNameFor: (entry) =>
                              _categoryName(ref, entry.categoryId),
                          quoteLabelFor: (entry) =>
                              _quoteLabel(ref, entry.quoteId),
                          activityItems: activityAsync.value ?? const [],
                          breakpoint: _tableBreakpoint,
                          onEntryTap: (entry) => _openEntry(entry),
                          onActivityTap: (item) => context.push(
                            AppRoutes.financialDetail(item.entryId),
                          ),
                          receiptEntryIds: receiptEntryIds,
                          onReceiptTap: (entry) =>
                              _openReceipt(context, ref, entry),
                          onClearFilters: () => ref
                              .read(financialEntryFiltersProvider.notifier)
                              .clear(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: _horizontalPadding),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(
          key: Key('financial_loading_indicator'),
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Não foi possível carregar o financeiro.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyLarge,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  key: const Key('financial_retry_button'),
                  onPressed: () =>
                      ref.read(financialEntriesProvider.notifier).reload(),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom band: entries table (or card list on narrow widths) beside the
/// activity feed, exactly as in the reference composition.
class _BottomBand extends StatelessWidget {
  const _BottomBand({
    required this.entries,
    required this.filtersActive,
    required this.categoryNameFor,
    required this.quoteLabelFor,
    required this.activityItems,
    required this.breakpoint,
    required this.onEntryTap,
    required this.onActivityTap,
    required this.onClearFilters,
    required this.receiptEntryIds,
    required this.onReceiptTap,
  });

  final List<FinancialEntry> entries;
  final bool filtersActive;
  final String? Function(FinancialEntry entry) categoryNameFor;
  final String? Function(FinancialEntry entry) quoteLabelFor;
  final List<FinancialActivityItem> activityItems;
  final double breakpoint;
  final ValueChanged<FinancialEntry> onEntryTap;
  final ValueChanged<FinancialActivityItem> onActivityTap;
  final VoidCallback onClearFilters;
  final Set<String> receiptEntryIds;
  final ValueChanged<FinancialEntry> onReceiptTap;

  @override
  Widget build(BuildContext context) {
    final activities = FinancialActivityPanel(
      items: activityItems,
      onActivityTap: onActivityTap,
    );

    if (entries.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionTitle('ÚLTIMOS LANÇAMENTOS'),
          const SizedBox(height: 12),
          FinancialEmptyState(
            hasActiveFilters: filtersActive,
            onClearFilters: onClearFilters,
          ),
          const SizedBox(height: 18),
          activities,
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= breakpoint;
        final tableBlock = Column(
          key: const Key('financial_entry_list'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(
              'ÚLTIMOS LANÇAMENTOS',
              trailing:
                  '${entries.length} ${entries.length == 1 ? 'registro' : 'registros'}',
            ),
            const SizedBox(height: 12),
            FinancialEntriesTable(
              entries: entries,
              categoryNameFor: categoryNameFor,
              onEntryTap: onEntryTap,
              entryIdsWithReceipt: receiptEntryIds,
              onReceiptTap: onReceiptTap,
            ),
          ],
        );

        if (!wide) {
          final list = Column(
            key: const Key('financial_entry_list'),
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                FinancialEntryListItem(
                  key: Key('financial_entry_item_${entries[i].id}'),
                  entry: entries[i],
                  categoryName: categoryNameFor(entries[i]),
                  quoteLabel: quoteLabelFor(entries[i]),
                  onTap: () => onEntryTap(entries[i]),
                ),
              ],
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionTitle(
                'ÚLTIMOS LANÇAMENTOS',
                trailing:
                    '${entries.length} ${entries.length == 1 ? 'registro' : 'registros'}',
              ),
              const SizedBox(height: 12),
              list,
              const SizedBox(height: 18),
              activities,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 72, child: tableBlock),
            const SizedBox(width: 16),
            Expanded(flex: 28, child: activities),
          ],
        );
      },
    );
  }
}

/// Gold bar + uppercase title used above every panel.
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
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.gold,
              fontSize: 10.5,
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
              fontSize: 10.5,
            ),
          ),
      ],
    );
  }
}
