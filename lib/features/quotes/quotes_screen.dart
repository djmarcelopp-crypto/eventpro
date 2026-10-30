import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/feedback/context_keys.dart';
import '../../core/feedback/models/user_feedback.dart';
import '../../core/feedback/providers/user_feedbacks_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/module_reader/module_reader.dart';
import '../../core/widgets/app_section_header.dart';
import 'models/quote.dart';
import 'models/quote_status.dart';
import 'quote_list_feedback.dart';
import 'providers/quotes_provider.dart';
import 'utils/quotes_navigation.dart';
import 'widgets/quote_list_item.dart';
import 'widgets/quote_reader_panel.dart';
import 'widgets/quotes_empty_state.dart';
import 'widgets/quotes_mobile_view.dart';
import 'widgets/quotes_page_header.dart';
import 'widgets/quotes_search_field.dart';
import 'widgets/quotes_status_filter_bar.dart';

class QuotesScreen extends ConsumerStatefulWidget {
  const QuotesScreen({super.key});

  @override
  ConsumerState<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends ConsumerState<QuotesScreen> {
  final TextEditingController _searchController = TextEditingController();
  QuoteStatus? _statusFilter;
  String _query = '';

  /// PADRÃO DE NAVEGAÇÃO DOS MÓDULOS — orçamento em leitura ampliada.
  String? _readerQuoteId;

  void _openQuote(Quote quote) {
    if (ModuleReaderLayout.isWide(context)) {
      setState(() => _readerQuoteId = quote.id);
      return;
    }
    context.push(AppRoutes.quotesDetail(quote.id));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openNewQuote() async {
    final created = await context.push<bool>(AppRoutes.quotesNew);

    if (created == true && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          QuoteListFeedbackPresenter.showSnackBar(QuoteListFeedback.saved);
        }
      });
    }
  }

  void _openFeedbackList() {
    context.push(AppRoutes.quotesFeedback);
  }

  Future<void> _openFeedbackDialog() async {
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => const _FeedbackDialog(),
    );
    if (submitted == true && mounted) {
      _showFeedbackSentSnackBar();
    }
  }

  void _showFeedbackSentSnackBar() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Obrigado pelo seu feedback!'),
          backgroundColor: AppColors.success,
        ),
      );
  }

  bool _matchesQuery(Quote quote, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return true;
    }

    final eventName = quote.eventSnapshot.name?.toLowerCase() ?? '';
    return quote.number.toLowerCase().contains(q) ||
        quote.clientSnapshot.displayName.toLowerCase().contains(q) ||
        eventName.contains(q);
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _statusFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final quotes = ref.watch(quotesProvider);
    final sortedQuotes = List.of(quotes)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final visibleQuotes = List.of(sortedQuotes).where((quote) {
      final byStatus = _statusFilter == null || quote.status == _statusFilter;
      return byStatus && _matchesQuery(quote, _query);
    }).toList();

    final hasActiveFilters = _query.trim().isNotEmpty || _statusFilter != null;

    Quote? selectedQuote;
    for (final quote in sortedQuotes) {
      if (quote.id == _readerQuoteId) {
        selectedQuote = quote;
        break;
      }
    }

    // Abaixo do breakpoint a lista usa a composição própria do celular. O
    // cabeçalho, porém, é o MESMO das outras telas de módulo — só o corpo muda.
    final isMobile =
        MediaQuery.sizeOf(context).width < QuotesMobileView.breakpoint;

    // O cabeçalho é ÚNICO nas seis telas de módulo, inclusive no celular: seta
    // em caixa dourada, "COMERCIAL", título completo e a ação do topo. Antes o
    // celular tinha um cabeçalho próprio (título de 22 sem seta de voltar), e a
    // tela ficava diferente das demais justamente no aparelho do dia a dia.
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: QuotesPageHeader(
        title: 'Orçamentos',
        onBack: () => QuotesNavigation.leaveQuotes(context),
        onNewQuote: _openNewQuote,
        // Lista vazia: o CTA vive no estado vazio, não duplicado no topo.
        showNewQuoteButton: quotes.isNotEmpty,
        actions: [
          if (!isMobile && quotes.isNotEmpty)
            IconButton(
              key: const Key('quotes_feedback_list_button'),
              icon: const Icon(Icons.rate_review_outlined),
              tooltip: 'Feedback dos usuários',
              onPressed: _openFeedbackList,
            ),
        ],
      ),
      body: quotes.isEmpty
          ? QuotesEmptyState(onNewQuote: _openNewQuote)
          : ModuleReaderLayout(
              list: isMobile
          ? QuotesMobileView(
              quotes: quotes,
              visibleQuotes: visibleQuotes,
              searchController: _searchController,
              onQueryChanged: (value) => setState(() => _query = value),
              statusFilter: _statusFilter,
              onStatusChanged: (value) =>
                  setState(() => _statusFilter = value),
              onOpenQuote: (quote) => _openQuote(quote),
              onFeedbackList: _openFeedbackList,
              onFeedbackDialog: _openFeedbackDialog,
              onClearFilters: _clearFilters,
              hasActiveFilters: hasActiveFilters,
            )
          : ListView(
              key: const Key('quotes_list'),
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    QuotesSearchField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() => _query = value);
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: QuotesStatusFilterBar(
                            selected: _statusFilter,
                            onChanged: (value) {
                              setState(() => _statusFilter = value);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          key: const Key('quotes_feedback_trigger_button'),
                          tooltip: 'O que achou da busca?',
                          onPressed: _openFeedbackDialog,
                          icon: const Icon(Icons.feedback_outlined),
                          color: AppColors.secondaryText,
                        ),
                        if (hasActiveFilters) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            key: const Key('quotes_clear_filters_icon_button'),
                            tooltip: 'Limpar filtros',
                            onPressed: _clearFilters,
                            icon: const Icon(Icons.filter_alt_off),
                            color: AppColors.secondaryText,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 28),
                    AppSectionHeader(
                      title: 'Todos os orçamentos',
                      trailing: Text(
                        visibleQuotes.length == 1
                            ? '1 resultado'
                            : '${visibleQuotes.length} resultados',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (visibleQuotes.isEmpty)
                      _EmptyFilterResult(
                        hasActiveFilters: hasActiveFilters,
                        onClearAll: _clearFilters,
                      )
                    else
                      for (final quote in visibleQuotes)
                        Column(
                          children: [
                            QuoteListItem(
                              quote: quote,
                              onTap: () => _openQuote(quote),
                            ),
                            const Divider(
                              height: 1,
                              thickness: 1,
                              color: AppColors.border,
                            ),
                          ],
                        ),
                    const SizedBox(height: 8),
                  ],
                ),
              ],
            ),
              detail: selectedQuote == null
                  ? null
                  : QuoteReaderPanel(
                      quote: selectedQuote,
                      onOpenDetail: () => context.push(
                        AppRoutes.quotesDetail(selectedQuote!.id),
                      ),
                    ),
              placeholder: const ModuleReaderPlaceholder(
                message: 'Ficha ampliada do orçamento',
              ),
            ),
    );
  }
}

class _EmptyFilterResult extends StatelessWidget {
  const _EmptyFilterResult({
    required this.hasActiveFilters,
    required this.onClearAll,
  });

  final bool hasActiveFilters;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off,
            size: 32,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 8),
          Text(
            hasActiveFilters ? 'Nenhum orçamento encontrado' : 'Sem orçamentos',
            style: AppTextStyles.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'Ajuste a busca ou o filtro de status para ver mais resultados.'
                : 'Crie seu primeiro orçamento.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 16),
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

/// Dialog that collects feedback about the quotes search/filter (LOTE 6).
/// Persists the reaction + optional comment via the user feedback provider.
class _FeedbackDialog extends ConsumerStatefulWidget {
  const _FeedbackDialog();

  @override
  ConsumerState<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends ConsumerState<_FeedbackDialog> {
  UserFeedbackReaction? _reaction;
  final TextEditingController _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reaction = _reaction;
    if (reaction == null) {
      return;
    }
    final saved = await ref
        .read(userFeedbacksProvider.notifier)
        .add(
          contextKey: UserFeedbackContextKeys.quotesSearch,
          reaction: reaction,
          comment: _commentController.text,
        );
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('O que achou da busca?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Sua opinião ajuda a melhorar a busca e o filtro de orçamentos.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ReactionButton(
                label: 'Ajudou',
                value: UserFeedbackReaction.positive.name,
                icon: Icons.thumb_up_alt_rounded,
                color: AppColors.success,
                selected: _reaction == UserFeedbackReaction.positive,
                onTap: () =>
                    setState(() => _reaction = UserFeedbackReaction.positive),
              ),
              const SizedBox(width: 16),
              _ReactionButton(
                label: 'Não ajudou',
                value: UserFeedbackReaction.negative.name,
                icon: Icons.thumb_down_alt_rounded,
                color: AppColors.error,
                selected: _reaction == UserFeedbackReaction.negative,
                onTap: () =>
                    setState(() => _reaction = UserFeedbackReaction.negative),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('quotes_feedback_comment_field'),
            controller: _commentController,
            maxLines: 3,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: 'Comentário (opcional)',
              hintText: 'O que poderia ser melhor?',
              filled: true,
              fillColor: AppColors.surfaceVariant,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          key: const Key('quotes_feedback_submit_button'),
          onPressed: _reaction == null ? null : _submit,
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}

class _ReactionButton extends StatelessWidget {
  const _ReactionButton({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('quotes_feedback_reaction_$value'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? color : AppColors.secondaryText),
            const SizedBox(height: 6),
            Text(
              label,
              style: AppTextStyles.caption.copyWith(
                color: selected ? color : AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
