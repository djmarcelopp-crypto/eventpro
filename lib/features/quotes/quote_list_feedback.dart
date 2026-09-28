import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../main.dart';
import 'data/repositories/quote_deletion_result.dart';

enum QuoteListFeedback {
  saved,
  updated,
  markedAsSent,
  approved,
  rejected,
  cancelled,
  reopenedForEditing,
  statusChangeFailed,
  deleted,
  deletionBlocked,
}

abstract class QuoteListFeedbackPresenter {
  static String message(QuoteListFeedback feedback) {
    return switch (feedback) {
      QuoteListFeedback.saved => 'Orçamento salvo como rascunho',
      QuoteListFeedback.updated => 'Orçamento atualizado com sucesso',
      QuoteListFeedback.markedAsSent => 'Orçamento marcado como enviado',
      QuoteListFeedback.approved => 'Orçamento aprovado',
      QuoteListFeedback.rejected => 'Orçamento recusado',
      QuoteListFeedback.cancelled => 'Orçamento cancelado',
      QuoteListFeedback.reopenedForEditing => 'Orçamento reaberto para edição',
      QuoteListFeedback.statusChangeFailed =>
        'Esta alteração de status não é permitida',
      QuoteListFeedback.deleted => 'Orçamento excluído',
      QuoteListFeedback.deletionBlocked => blockingDeletionMessage(const []),
    };
  }

  /// Human-readable list of the dependencies that block a physical delete.
  static String blockingDeletionMessage(
    List<QuoteDeletionBlockReason> reasons,
  ) {
    final labels = reasons.map(_blockLabel).join(', ');
    if (labels.isEmpty) {
      return 'Não é possível excluir este orçamento.';
    }
    return 'Não é possível excluir: este orçamento está vinculado a '
        '$labels.';
  }

  static String _blockLabel(QuoteDeletionBlockReason reason) {
    return switch (reason) {
      QuoteDeletionBlockReason.contracts => 'contrato(s)',
      QuoteDeletionBlockReason.invoices => 'fatura(s)',
      QuoteDeletionBlockReason.operationalLots => 'lote(s) operacional(is)',
      QuoteDeletionBlockReason.financialEntries =>
        'lançamento(s) financeiro(s)',
    };
  }

  static Color backgroundColor(QuoteListFeedback feedback) {
    return switch (feedback) {
      QuoteListFeedback.statusChangeFailed ||
      QuoteListFeedback.deletionBlocked => AppColors.error,
      _ => AppColors.success,
    };
  }

  static void showSnackBar(QuoteListFeedback feedback, {int retryCount = 0}) {
    final messenger = EventProApp.scaffoldMessengerKey.currentState;
    if (messenger == null) {
      if (retryCount >= 5) {
        return;
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        showSnackBar(feedback, retryCount: retryCount + 1);
      });
      return;
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message(feedback),
            style: const TextStyle(color: AppColors.white),
          ),
          backgroundColor: backgroundColor(feedback),
        ),
      );
  }

  /// Shows a free-text message (used for deletion block reasons).
  static void showText(String text, {bool isError = false}) {
    final messenger = EventProApp.scaffoldMessengerKey.currentState;
    if (messenger == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showText(text, isError: isError);
      });
      return;
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text, style: const TextStyle(color: AppColors.white)),
          backgroundColor: isError ? AppColors.error : AppColors.success,
        ),
      );
  }
}
