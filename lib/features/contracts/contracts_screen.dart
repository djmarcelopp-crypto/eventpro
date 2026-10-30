import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_empty_state.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import '../../core/widgets/module_reader/module_reader.dart';
import '../quotes/providers/quotes_provider.dart';
import '../quotes/models/quote_status.dart';
import '../quotes/providers/quote_repository_provider.dart';
import '../quotes/utils/quote_date_formatter.dart';
import 'models/contract.dart';
import 'models/contract_list_summary.dart';
import 'models/contract_status.dart';
import 'providers/contract_filters_provider.dart';
import 'providers/contract_list_summary_provider.dart';
import 'providers/contract_provider.dart';
import 'providers/filtered_contracts_provider.dart';
import 'utils/contract_quote_presenter.dart';
import 'widgets/approved_quotes_picker_sheet.dart';
import 'widgets/contract_filters_bar.dart';
import 'widgets/contract_reader_panel.dart';
import 'widgets/contract_status_badge.dart';
import 'widgets/contract_summary_cards.dart';
import 'widgets/contracts_page_header.dart';

class ContractsScreen extends ConsumerStatefulWidget {
  const ContractsScreen({super.key});

  @override
  ConsumerState<ContractsScreen> createState() => _ContractsScreenState();
}

class _ContractsScreenState extends ConsumerState<ContractsScreen> {
  /// PADRÃO DE NAVEGAÇÃO DOS MÓDULOS — contrato em leitura ampliada.
  String? _readerContractId;

  Future<void> _openGenerateContract(
    BuildContext context,
    WidgetRef ref,
  ) async {
    // Fonte REAL de orçamentos no momento do clique. Não depender do estado
    // efêmero do `quotesProvider` (build() => [] até o bootstrap hidratar):
    // a tela Contratos pode ser aberta sem os orçamentos ainda hidratados,
    // o que faria `eligible` ficar vazio ("Não há orçamentos...") e impedir
    // a geração mesmo com orçamentos aprovados reais.
    final allQuotes = await ref.read(quoteRepositoryProvider).listAll();
    final quotes = allQuotes.where((q) => q.status == QuoteStatus.approved);
    final contracts = ref.read(contractProvider).value ?? const [];
    final occupiedQuoteIds = {
      for (final c in contracts)
        if (c.status.isActive) c.quoteId,
    };
    final eligible = quotes
        .where((q) => !occupiedQuoteIds.contains(q.id))
        .toList();

    if (eligible.isEmpty) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não há orçamentos aprovados sem contrato ativo no momento.',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) {
      return;
    }
    ApprovedQuotesPickerSheet.show(context, eligible);
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(filteredContractsProvider);
    final summaryAsync = ref.watch(contractListSummaryProvider);
    final filters = ref.watch(contractFiltersProvider);
    // Keep quotes warm so contract cards can resolve client/event/value.
    ref.watch(quotesProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: ContractsPageHeader(
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.dashboard);
          }
        },
        actions: [
          AppHeaderAction(
            key: const Key('contract_generate_button'),
            glyph: AppIconGlyph.add,
            tooltip: 'Gerar contrato',
            onPressed: () => _openGenerateContract(context, ref),
          ),
          AppHeaderAction(
            key: const Key('contract_clauses_library_button'),
            glyph: AppIconGlyph.library,
            tooltip: 'Biblioteca de cláusulas',
            onPressed: () => context.push(AppRoutes.contractClauseLibrary),
          ),
          AppHeaderAction(
            key: const Key('contract_templates_button'),
            glyph: AppIconGlyph.documents,
            tooltip: 'Modelos de contrato',
            onPressed: () => context.push(AppRoutes.contractTemplates),
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          final summary = summaryAsync.value ?? ContractListSummary.empty;

          Contract? selectedContract;
          for (final contract in items) {
            if (contract.id == _readerContractId) {
              selectedContract = contract;
              break;
            }
          }
          final selectedQuote = selectedContract == null
              ? null
              : ref
                    .read(quotesProvider.notifier)
                    .findById(selectedContract.quoteId);

          return ModuleReaderLayout(
            list: CustomScrollView(
            key: const Key('contracts_scroll'),
            slivers: [
              // Lista realmente vazia (sem contrato nenhum e sem filtro ativo):
              // a tela fica limpa — ícone, mensagem curta e UM CTA central.
              // Resumo e filtros só aparecem quando existe conteúdo para
              // resumir ou filtrar.
              if (items.isEmpty && !filters.hasActiveFilters)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    child: Center(
                      child: AppEmptyState(
                        title: 'Nenhum contrato ainda',
                        message:
                            'Gere um contrato a partir de um orçamento aprovado.',
                        iconWidget: AppIcon(
                          AppIconGlyph.documents,
                          size: 48,
                          color: AppColors.primary,
                        ),
                        primaryActionLabel: 'Gerar contrato',
                        primaryActionKey: const Key(
                          'contracts_empty_generate_button',
                        ),
                        onPrimaryAction: () =>
                            _openGenerateContract(context, ref),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ContractSummaryCards(summary: summary),
                        const SizedBox(height: 28),
                        ContractFiltersBar(
                          filters: filters,
                          onStatusChanged: (status) => ref
                              .read(contractFiltersProvider.notifier)
                              .setStatus(status),
                          onNumberQueryChanged: (query) => ref
                              .read(contractFiltersProvider.notifier)
                              .setNumberQuery(query),
                          onClear: () =>
                              ref.read(contractFiltersProvider.notifier).clear(),
                        ),
                      ],
                    ),
                  ),
                ),
              if (items.isEmpty && filters.hasActiveFilters)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                    child: AppEmptyState(
                      title: 'Nenhum contrato encontrado',
                      message:
                          'Nenhum contrato corresponde ao filtro atual. Limpe os filtros para ver todos.',
                      iconWidget: AppIcon(
                        AppIconGlyph.documents,
                        size: 48,
                        color: AppColors.primary,
                      ),
                      primaryActionLabel: 'Limpar filtros',
                      primaryActionKey: const Key(
                        'contracts_empty_clear_button',
                      ),
                      onPrimaryAction: () =>
                          ref.read(contractFiltersProvider.notifier).clear(),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final contract = items[index];
                      final quote = ref
                          .read(quotesProvider.notifier)
                          .findById(contract.quoteId);
                      return _ContractListItem(
                        key: Key('contract_list_item_${contract.id}'),
                        contractNumber: contract.contractNumber,
                        status: contract.status,
                        clientName: ContractQuotePresenter.clientName(quote),
                        eventName: ContractQuotePresenter.eventName(quote),
                        eventDate: ContractQuotePresenter.eventDate(quote),
                        originNumber: ContractQuotePresenter.originNumber(
                          quote,
                        ),
                        value: ContractQuotePresenter.value(quote),
                        generatedAt: contract.generatedAt,
                        signedAt: contract.signedAt,
                        onTap: () {
                          if (ModuleReaderLayout.isWide(context)) {
                            setState(() => _readerContractId = contract.id);
                            return;
                          }
                          context.push(AppRoutes.contractDetail(contract.id));
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
            detail: selectedContract == null
                ? null
                : ContractReaderPanel(
                    contract: selectedContract,
                    quote: selectedQuote,
                    onOpenDetail: () => context.push(
                      AppRoutes.contractDetail(selectedContract!.id),
                    ),
                  ),
            placeholder: const ModuleReaderPlaceholder(
              message: 'Ficha ampliada do contrato',
            ),
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(message: '$error'),
      ),
    );
  }
}

class _ContractListItem extends StatelessWidget {
  const _ContractListItem({
    super.key,
    required this.contractNumber,
    required this.status,
    required this.clientName,
    required this.eventName,
    required this.eventDate,
    this.originNumber,
    required this.value,
    required this.generatedAt,
    required this.signedAt,
    required this.onTap,
  });

  final String contractNumber;
  final ContractStatus status;
  final String clientName;
  final String eventName;
  final String eventDate;
  final String? originNumber;
  final String value;
  final DateTime? generatedAt;
  final DateTime? signedAt;
  final VoidCallback onTap;

  String _formatDate(DateTime? value) {
    if (value == null) return '—';
    return QuoteDateFormatter.format(value);
  }

  @override
  Widget build(BuildContext context) {
    final origin = originNumber;
    // Rodapé enxuto para 430 pt: data do evento, origem e assinatura. "Gerado"
    // saía junto e a linha passava de 1000 pt — cortada em toda a lista.
    final metaParts = <String>['Evento: $eventDate'];
    if (origin != null && origin.isNotEmpty) {
      // "Origem:" nomeia o vínculo — só o número solto não diz de onde veio.
      metaParts.add('Origem: $origin');
    }
    if (signedAt != null) {
      metaParts.add('Assinado: ${_formatDate(signedAt)}');
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 14, 15),
          // Duas faixas, como no Financeiro e no Catálogo: na linha única o
          // valor + seta tomavam ~110 pt e o nome do cliente aparecia cortado
          // em 430. Agora o cabeçalho carrega número e estado, o corpo o
          // cliente e o evento, e o rodapé o valor com a origem.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 3,
                    height: 18,
                    decoration: BoxDecoration(
                      color: _statusColor(status),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      contractNumber,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: ContractStatusBadge(status: status),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                clientName,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.white.withValues(alpha: 0.92),
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                eventName,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                  fontSize: 12.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              // O rodapé de metadados fica no corpo, em até duas linhas: na
              // faixa do valor ele era espremido para ~200 pt e saía com
              // reticências em todos os cartões.
              Text(
                metaParts.join('  ·  '),
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.46),
                  fontSize: 11,
                  height: 1.35,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Container(
                height: 1,
                color: AppColors.white.withValues(alpha: 0.05),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  const Spacer(),
                  Text(
                    value,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.primary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.primary.withValues(alpha: 0.8),
                    size: 20,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(ContractStatus status) {
    return switch (status) {
      ContractStatus.draft => AppColors.secondaryText,
      ContractStatus.generated => AppColors.primary,
      ContractStatus.sent => AppColors.warning,
      ContractStatus.signed => AppColors.success,
      ContractStatus.cancelled => AppColors.error,
      ContractStatus.expired => AppColors.secondaryText,
    };
  }
}
