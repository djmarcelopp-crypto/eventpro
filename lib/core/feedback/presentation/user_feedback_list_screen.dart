import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_page_header.dart';
import '../context_keys.dart';
import '../models/user_feedback.dart';
import '../providers/user_feedbacks_provider.dart';

/// Simple read-only list of collected user feedback (LOTE 6).
class UserFeedbackListScreen extends ConsumerWidget {
  const UserFeedbackListScreen({super.key});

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          return ListView.separated(
            key: const Key('user_feedback_list'),
            padding: const EdgeInsets.all(24),
            itemCount: feedbacks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final feedback = feedbacks[index];
              final positive = feedback.reaction ==
                  UserFeedbackReaction.positive;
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
                          color: positive
                              ? AppColors.success
                              : AppColors.error,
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
            },
          );
        },
      ),
    );
  }
}
