import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_page_header.dart';
import '../context_keys.dart';
import '../models/user_feedback.dart';
import '../providers/user_feedbacks_provider.dart';

/// Read-only list of collected user feedback (LOTE 6), with an aggregate
/// counter, a reaction filter and per-item delete.
class UserFeedbackListScreen extends ConsumerStatefulWidget {
  const UserFeedbackListScreen({super.key});

  @override
  ConsumerState<UserFeedbackListScreen> createState() =>
      _UserFeedbackListScreenState();
}

enum _FeedbackFilter {
  all,
  positive,
  negative,
}

class _UserFeedbackListScreenState
    extends ConsumerState<UserFeedbackListScreen> {
  _FeedbackFilter _filter = _FeedbackFilter.all;

  String _reactionLabel(UserFeedback feedback) {
    final positive = feedback.reaction == UserFeedbackReaction.positive;
    if (feedback.contextKey == UserFeedbackContextKeys.quotesSearch) {
      return positive ? 'Busca ajudou' : 'Busca não ajudou';
    }
    return positive ? 'Positivo' : 'Negativo';
  }

  String _contextLabel(String contextKey) {
    if (contextKey == UserFeedbackContextKeys.quotesSearch) {
      return 'Busca / filtro de orçamentos';
    }
    return contextKey;
  }

  String _formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/${local.year} $hour:$minute';
  }

  bool _matches(UserFeedback feedback) {
    return switch (_filter) {
      _FeedbackFilter.all => true,
      _FeedbackFilter.positive =>
        feedback.reaction == UserFeedbackReaction.positive,
      _FeedbackFilter.negative =>
        feedback.reaction == UserFeedbackReaction.negative,
    };
  }

  Future<void> _confirmAndDelete(UserFeedback feedback) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir feedback?'),
        content: const Text('Esta ação não pode ser desfeita.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const Key('user_feedback_delete_confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await ref
        .read(userFeedbacksProvider.notifier)
        .remove(feedback.id);
  }

  @override
  Widget build(BuildContext context) {
    final feedbacksAsync = ref.watch(userFeedbacksProvider);

    return Scaffold(
      appBar: AppPageHeader(
        title: 'Feedback dos usuários',
        forceBack: true,
      ),
      body: feedbacksAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (feedbacks) {
          if (feedbacks.isEmpty) {
            return const Center(child: Text('Nenhum feedback coletado ainda'));
          }

          final positiveCount = feedbacks
              .where((f) => f.reaction == UserFeedbackReaction.positive)
              .length;
          final negativeCount = feedbacks.length - positiveCount;
          final visible =
              List.of(feedbacks).where(_matches).toList(growable: false);

          if (visible.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _SummaryHeader(
                  total: feedbacks.length,
                  positive: positiveCount,
                  negative: negativeCount,
                ),
                const SizedBox(height: 16),
                _FilterChips(
                  selected: _filter,
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: 24),
                const Center(
                  child: Text('Nenhum feedback para este filtro'),
                ),
              ],
            );
          }

          return ListView(
            key: const Key('user_feedback_list'),
            padding: const EdgeInsets.all(24),
            children: [
              _SummaryHeader(
                total: feedbacks.length,
                positive: positiveCount,
                negative: negativeCount,
              ),
              const SizedBox(height: 16),
              _FilterChips(
                selected: _filter,
                onChanged: (value) => setState(() => _filter = value),
              ),
              const SizedBox(height: 16),
              for (final feedback in visible) ...[
                _buildFeedbackCard(feedback),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildFeedbackCard(UserFeedback feedback) {
    final positive =
        feedback.reaction == UserFeedbackReaction.positive;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                positive
                    ? Icons.thumb_up_alt_rounded
                    : Icons.thumb_down_alt_rounded,
                color: positive ? AppColors.success : AppColors.error,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _reactionLabel(feedback),
                      style: AppTextStyles.titleMedium,
                    ),
                    Text(
                      _contextLabel(feedback.contextKey),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatDate(feedback.createdAt),
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: Key('user_feedback_delete_${feedback.id}'),
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline),
                color: AppColors.secondaryText,
                onPressed: () => _confirmAndDelete(feedback),
              ),
            ],
          ),
          if (feedback.comment != null &&
              feedback.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              feedback.comment!,
              style: AppTextStyles.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}

/// Aggregate counter shown at the top of the feedback list.
class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({
    required this.total,
    required this.positive,
    required this.negative,
  });

  final int total;
  final int positive;
  final int negative;

  Widget _stat(String label, int value, Color? color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: AppTextStyles.headlineMedium.copyWith(
                color: color ?? AppColors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _stat('Total', total, null),
        const SizedBox(width: 10),
        _stat('Positivos', positive, AppColors.success),
        const SizedBox(width: 10),
        _stat('Negativos', negative, AppColors.error),
      ],
    );
  }
}

/// Reaction filter chips.
class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onChanged});

  final _FeedbackFilter selected;
  final ValueChanged<_FeedbackFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _chip(_FeedbackFilter.all, 'Todos'),
        const SizedBox(width: 8),
        _chip(_FeedbackFilter.positive, 'Positivos'),
        const SizedBox(width: 8),
        _chip(_FeedbackFilter.negative, 'Negativos'),
      ],
    );
  }

  Widget _chip(_FeedbackFilter value, String label) {
    final isSelected = value == selected;
    return ChoiceChip(
      key: Key('user_feedback_filter_${value.name}'),
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onChanged(value),
    );
  }
}
