import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/feedback/context_keys.dart';
import '../../core/feedback/models/user_feedback.dart';
import '../../core/feedback/providers/user_feedbacks_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import 'models/quote.dart';
import 'models/quote_status.dart';
import 'quote_list_feedback.dart';
import 'providers/quotes_provider.dart';
import 'utils/quotes_navigation.dart';
import 'widgets/quote_list_item.dart';
import 'widgets/quotes_empty_state.dart';

class QuotesScreen extends ConsumerStatefulWidget {
  const QuotesScreen({super.key});

  @override
  ConsumerState<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends ConsumerState<QuotesScreen> {
  static const _maxContentWidth = 960.0;

  final TextEditingController _searchController = TextEditingController();
  QuoteStatus? _statusFilter;
  String _query = '';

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

    final eventName =
        quote.eventSnapshot.name?.toLowerCase() ?? '';
    return quote.number.toLowerCase().contains(q) ||
        quote.clientSnapshot.displayName.toLowerCase().contains(q) ||
        eventName.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final quotes = ref.watch(quotesProvider);
    final sortedQuotes = List.of(quotes)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final visibleQuotes = List.of(sortedQuotes).where((quote) {
      final byStatus =
          _statusFilter == null || quote.status == _statusFilter;
      return byStatus && _matchesQuery(quote, _query);
    }).toList();

    return Scaffold(
      appBar: AppPageHeader(
        title: 'Orçamentos',
        onBack: () => QuotesNavigation.leaveQuotes(context),
        forceBack: true,
        actions: [
          if (quotes.isNotEmpty)
            IconButton(
              key: const Key('quotes_feedback_list_button'),
              icon: const Icon(Icons.rate_review_outlined),
              tooltip: 'Feedback dos usuários',
              onPressed: _openFeedbackList,
            ),
          if (quotes.isNotEmpty)
            IconButton(
              key: const Key('quotes_app_bar_new_button'),
              icon: const Icon(Icons.add),
              tooltip: 'Novo orçamento',
              onPressed: _openNewQuote,
            ),
        ],
      ),
      body: quotes.isEmpty
          ? QuotesEmptyState(
              onNewQuote: _openNewQuote,
            )
          : Column(
              children: [
                _QuotesFilterBar(
                  searchController: _searchController,
                  statusFilter: _statusFilter,
                  hasActiveFilters: _query.trim().isNotEmpty ||
                      _statusFilter != null,
                  resultCount: visibleQuotes.length,
                  onFeedback: _openFeedbackDialog,
                  onQueryChanged: (value) {
                    setState(() => _query = value);
                  },
                  onStatusChanged: (value) {
                    setState(() => _statusFilter = value);
                  },
                  onClear: () {
                    _searchController.clear();
                    setState(() {
                      _query = '';
                      _statusFilter = null;
                    });
                  },
                ),
                Expanded(
                  child: visibleQuotes.isEmpty
                      ? _EmptyFilterResult(
                          hasActiveFilters:
                              _query.trim().isNotEmpty || _statusFilter != null,
                          onClearAll: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                              _statusFilter = null;
                            });
                          },
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            final crossAxisCount = width >= 1100
                                ? 3
                                : width >= 720
                                    ? 2
                                    : 1;

                            return Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: _maxContentWidth,
                                ),
                                child: GridView.builder(
                                  key: const Key('quotes_list_grid'),
                                  padding: const EdgeInsets.all(24),
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                    childAspectRatio:
                                        crossAxisCount == 1 ? 2.4 : 1.15,
                                  ),
                                  itemCount: visibleQuotes.length,
                                  itemBuilder: (context, index) {
                                    return QuoteListItem(
                                      quote: visibleQuotes[index],
                                      onTap: () => context.push(
                                        AppRoutes.quotesDetail(
                                          visibleQuotes[index].id,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _QuotesFilterBar extends StatelessWidget {
  const _QuotesFilterBar({
    required this.searchController,
    required this.statusFilter,
    required this.hasActiveFilters,
    required this.resultCount,
    required this.onFeedback,
    required this.onQueryChanged,
    required this.onStatusChanged,
    required this.onClear,
  });

  final TextEditingController searchController;
  final QuoteStatus? statusFilter;
  final bool hasActiveFilters;
  final int resultCount;
  final VoidCallback onFeedback;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<QuoteStatus?> onStatusChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('quotes_search_field'),
                  controller: searchController,
                  onChanged: onQueryChanged,
                  style: AppTextStyles.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Buscar por cliente, evento ou número...',
                    hintStyle: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: AppColors.surfaceVariant,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
              ),
              if (hasActiveFilters) ...[
                const SizedBox(width: 12),
                Text(
                  '$resultCount resultado${resultCount == 1 ? '' : 's'}',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
              const SizedBox(width: 12),
              _StatusFilterDropdown(
                value: statusFilter,
                onChanged: onStatusChanged,
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const Key('quotes_feedback_trigger_button'),
                tooltip: 'O que achou da busca?',
                onPressed: onFeedback,
                icon: const Icon(Icons.feedback_outlined),
                color: AppColors.secondaryText,
              ),
              if (hasActiveFilters) ...[
                const SizedBox(width: 4),
                IconButton(
                  key: const Key('quotes_clear_filters_icon_button'),
                  tooltip: 'Limpar filtros',
                  onPressed: onClear,
                  icon: const Icon(Icons.filter_alt_off),
                  color: AppColors.secondaryText,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusFilterDropdown extends StatelessWidget {
  const _StatusFilterDropdown({
    required this.value,
    required this.onChanged,
  });

  final QuoteStatus? value;
  final ValueChanged<QuoteStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<QuoteStatus?>(
          key: const Key('quotes_status_filter_dropdown'),
          value: value,
          hint: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.filter_list, size: 18),
              const SizedBox(width: 6),
              Text(
                'Status',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
            ],
          ),
          dropdownColor: AppColors.surface,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.white),
          iconEnabledColor: AppColors.mutedWhite,
          items: [
            DropdownMenuItem<QuoteStatus?>(
              value: null,
              child: Text('Todos os status'),
            ),
            for (final status in QuoteStatus.values)
              DropdownMenuItem<QuoteStatus?>(
                value: status,
                child: Text(status.label),
              ),
          ],
          onChanged: onChanged,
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 12),
          Text(
            hasActiveFilters ? 'Nenhum orçamento encontrado' : 'Sem orçamentos',
            style: AppTextStyles.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'Tente ajustar a busca ou o filtro de status.'
                : 'Crie seu primeiro orçamento.',
            style: AppTextStyles.bodyMedium.copyWith(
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
                onTap: () => setState(
                  () => _reaction = UserFeedbackReaction.positive,
                ),
              ),
              const SizedBox(width: 16),
              _ReactionButton(
                label: 'Não ajudou',
                value: UserFeedbackReaction.negative.name,
                icon: Icons.thumb_down_alt_rounded,
                color: AppColors.error,
                selected: _reaction == UserFeedbackReaction.negative,
                onTap: () => setState(
                  () => _reaction = UserFeedbackReaction.negative,
                ),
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

