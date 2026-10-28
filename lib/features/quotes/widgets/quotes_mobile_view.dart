import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/quote.dart';
import '../models/quote_status.dart';
import '../state/quote_form_state.dart';
import '../utils/quote_money_display.dart';
import 'quote_status_badge.dart';
import 'quotes_search_field.dart';
import 'quotes_status_filter_bar.dart';

/// ORÇAMENTOS — composição MOBILE.
///
/// A lista de desktop (cabeçalho de 108px, dois blocos de filtro e linhas de
/// tabela) não cabe em 430px sem espremer tipografia e cortar rótulos. Esta
/// composição mantém a MESMA informação e as MESMAS ações — busca, filtro por
/// status, feedback, criação e abertura do orçamento — reorganizadas na
/// linguagem das telas mobile aprovadas (Home 03 / Agenda 05):
/// título em serifada, ação circular dourada, faixa de indicadores e cartões.
///
/// Somente apresentação: nenhum provider, repositório ou regra é criado aqui.
class QuotesMobileView extends StatelessWidget {
  const QuotesMobileView({
    super.key,
    required this.quotes,
    required this.visibleQuotes,
    required this.searchController,
    required this.onQueryChanged,
    required this.statusFilter,
    required this.onStatusChanged,
    required this.onNewQuote,
    required this.onOpenQuote,
    required this.onFeedbackList,
    required this.onFeedbackDialog,
    required this.onClearFilters,
    required this.hasActiveFilters,
  });

  /// Abaixo desta largura a lista usa a composição mobile.
  static const double breakpoint = 700.0;

  static const double _hPad = 18.0;

  final List<Quote> quotes;
  final List<Quote> visibleQuotes;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final QuoteStatus? statusFilter;
  final ValueChanged<QuoteStatus?> onStatusChanged;
  final VoidCallback onNewQuote;
  final ValueChanged<Quote> onOpenQuote;
  final VoidCallback onFeedbackList;
  final VoidCallback onFeedbackDialog;
  final VoidCallback onClearFilters;
  final bool hasActiveFilters;

  int get _pendingCount => quotes
      .where(
        (quote) =>
            quote.status == QuoteStatus.draft ||
            quote.status == QuoteStatus.sent,
      )
      .length;

  int get _approvedCount =>
      quotes.where((quote) => quote.status == QuoteStatus.approved).length;

  int get _totalCents =>
      quotes.fold<int>(0, (sum, quote) => sum + quote.totalCents);

  String get _countLabel =>
      quotes.length == 1 ? '1 orçamento' : '${quotes.length} orçamentos';

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return ListView(
      key: const Key('quotes_list'),
      padding: EdgeInsets.fromLTRB(_hPad, 14, _hPad, 26 + bottomInset),
      children: [
        _MobileHeader(
          countLabel: _countLabel,
          totalLabel: QuoteMoneyDisplay.format(_totalCents),
          onNewQuote: onNewQuote,
        ),
        const SizedBox(height: 16),
        _IndicatorStrip(
          pending: _pendingCount,
          approved: _approvedCount,
          total: _totalCents,
        ),
        const SizedBox(height: 16),
        QuotesSearchField(
          controller: searchController,
          onChanged: onQueryChanged,
        ),
        const SizedBox(height: 12),
        // A barra já é um `Wrap`: em 430px ela quebra em duas linhas e mostra
        // TODOS os status. Antes estava presa em uma faixa de 36px com rolagem
        // horizontal, e o último chip aparecia cortado pela metade.
        QuotesStatusFilterBar(
          selected: statusFilter,
          onChanged: onStatusChanged,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                visibleQuotes.length == 1
                    ? '1 RESULTADO'
                    : '${visibleQuotes.length} RESULTADOS',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.42),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                ),
              ),
            ),
            _HeaderAction(
              actionKey: const Key('quotes_feedback_trigger_button'),
              icon: Icons.feedback_outlined,
              tooltip: 'O que achou da busca?',
              onPressed: onFeedbackDialog,
            ),
            const SizedBox(width: 4),
            _HeaderAction(
              actionKey: const Key('quotes_feedback_list_button'),
              icon: Icons.rate_review_outlined,
              tooltip: 'Feedback dos usuários',
              onPressed: onFeedbackList,
            ),
            if (hasActiveFilters) ...[
              const SizedBox(width: 4),
              _HeaderAction(
                actionKey: const Key('quotes_clear_filters_icon_button'),
                icon: Icons.filter_alt_off,
                tooltip: 'Limpar filtros',
                onPressed: onClearFilters,
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (visibleQuotes.isEmpty)
          _EmptyResult(
            hasActiveFilters: hasActiveFilters,
            onClearAll: onClearFilters,
          )
        else
          for (var i = 0; i < visibleQuotes.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _QuoteCard(
              quote: visibleQuotes[i],
              onTap: () => onOpenQuote(visibleQuotes[i]),
            ),
          ],
      ],
    );
  }
}

/// Marca + título em serifada e a ação principal em círculo dourado — o mesmo
/// gesto de cabeçalho da Agenda mobile.
class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.countLabel,
    required this.totalLabel,
    required this.onNewQuote,
  });

  final String countLabel;
  final String totalLabel;
  final VoidCallback onNewQuote;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'COMERCIAL',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Orçamentos',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.1,
                  color: AppColors.white.withValues(alpha: 0.96),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$countLabel · $totalLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 10.5,
                  color: AppColors.white.withValues(alpha: 0.42),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: 'Novo orçamento',
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              key: const Key('quotes_new_button'),
              customBorder: const CircleBorder(),
              onTap: onNewQuote,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.10),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.55),
                  ),
                ),
                child: const Icon(
                  Icons.add,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Faixa de três indicadores com divisórias finas — leitura de um segundo.
///
/// Sem moldura: na prancha os números vivem direto sobre o fundo, e o filete é
/// o único separador. Isso devolve largura útil à terceira coluna, que antes
/// encostava na borda do cartão.
class _IndicatorStrip extends StatelessWidget {
  const _IndicatorStrip({
    required this.pending,
    required this.approved,
    required this.total,
  });

  final int pending;
  final int approved;
  final int total;

  @override
  Widget build(BuildContext context) {
    final items = <(String, String, Color)>[
      ('EM ABERTO', '$pending', AppColors.primary),
      ('APROVADOS', '$approved', AppColors.success),
      ('VALOR TOTAL', QuoteMoneyDisplay.format(total), AppColors.white),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0)
            Container(
              width: 1,
              height: 28,
              margin: const EdgeInsets.only(top: 2, left: 2, right: 11),
              color: AppColors.white.withValues(alpha: 0.07),
            ),
          Expanded(
            flex: i == items.length - 1 ? 4 : 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  items[i].$1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                    color: AppColors.white.withValues(alpha: 0.44),
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    items[i].$2,
                    maxLines: 1,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: items[i].$3.withValues(alpha: 0.96),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Cartão de orçamento: número dourado como sobrancelha, cliente em destaque,
/// evento em uma linha e o valor no rodapé — sem competir com o status.
class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.quote, required this.onTap});

  final Quote quote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final eventName = quote.eventSnapshot.name?.trim() ?? '';
    final eventDate = QuoteListPresenter.formatEventDate(quote);
    final eventLine = [
      if (eventName.isNotEmpty) eventName,
      if (eventDate != '—') eventDate,
    ].join('  ·  ');

    return KeyedSubtree(
      key: Key('quote_list_item_${quote.id}'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('quote_list_item_tap_${quote.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 13, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        quote.number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // O selo nunca cresce além da largura restante: em telas de
                    // 390px ele encostava na borda e cortava a palavra.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: QuoteStatusBadge(status: quote.status),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  QuoteListPresenter.clientName(quote),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (eventLine.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    eventLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(height: 1, color: AppColors.border),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          QuoteListPresenter.formatTotal(quote),
                          maxLines: 1,
                          style: AppTextStyles.titleMedium.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Val. ${QuoteListPresenter.formatValidUntil(quote)}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.white.withValues(alpha: 0.40),
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.primary.withValues(alpha: 0.85),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.actionKey,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final Key actionKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: actionKey,
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      icon: Icon(icon, size: 18),
      color: AppColors.secondaryText,
    );
  }
}

class _EmptyResult extends StatelessWidget {
  const _EmptyResult({
    required this.hasActiveFilters,
    required this.onClearAll,
  });

  final bool hasActiveFilters;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off,
            size: 26,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 8),
          Text(
            hasActiveFilters ? 'Nenhum orçamento encontrado' : 'Sem orçamentos',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleSmall.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'Ajuste a busca ou o filtro de status para ver mais resultados.'
                : 'Crie seu primeiro orçamento.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
              fontSize: 11.5,
            ),
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              key: const Key('quotes_clear_filters_button'),
              onPressed: onClearAll,
              child: const Text('Limpar filtros'),
            ),
          ],
        ],
      ),
    );
  }
}
