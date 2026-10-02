import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'data/repositories/quote_deletion_result.dart';
import 'models/quote.dart';
import 'models/quote_status.dart';
import 'providers/quotes_provider.dart';
import 'quote_list_feedback.dart';
import 'state/quote_form_state.dart';
import 'utils/quote_detail_presenter.dart';
import 'utils/quote_guarantees.dart';
import 'utils/quotes_navigation.dart';
import 'widgets/quote_company_snapshot_missing_notice.dart';
import 'widgets/quote_delete_action.dart';
import 'widgets/quote_detail_page_header.dart';
import 'widgets/quote_detail_section.dart';
import 'widgets/quote_financial_summary.dart';
import 'widgets/quote_line_items_section.dart';
import 'widgets/quote_linked_modules_section.dart';
import 'widgets/quote_not_found_state.dart';
import 'widgets/quote_operation_section.dart';
import 'widgets/quote_pdf_actions_section.dart';
import 'widgets/quote_status_actions.dart';
import 'widgets/quote_status_history_list.dart';
import 'widgets/quote_summary_card.dart';

class QuoteDetailScreen extends ConsumerStatefulWidget {
  const QuoteDetailScreen({super.key, required this.quoteId});

  final String quoteId;

  @override
  ConsumerState<QuoteDetailScreen> createState() => _QuoteDetailScreenState();
}

class _QuoteDetailScreenState extends ConsumerState<QuoteDetailScreen> {
  static const _maxContentWidth = 1100.0;

  bool _transitioning = false;

  Future<bool?> _confirmTransition({
    required String title,
    required String content,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(title),
          content: Text(content),
          actions: [
            TextButton(
              key: const Key('quote_status_dialog_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('quote_status_dialog_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Confirmar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _transitionStatus({
    required QuoteStatus target,
    required String dialogTitle,
    required String dialogContent,
    required QuoteListFeedback successFeedback,
  }) async {
    if (_transitioning) {
      return;
    }

    final confirmed = await _confirmTransition(
      title: dialogTitle,
      content: dialogContent,
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _transitioning = true;
    });

    try {
      final success = await ref
          .read(quotesProvider.notifier)
          .transitionStatus(widget.quoteId, target);

      if (!mounted) {
        return;
      }

      if (!success) {
        QuoteListFeedbackPresenter.showSnackBar(
          QuoteListFeedback.statusChangeFailed,
        );
        return;
      }

      QuoteListFeedbackPresenter.showSnackBar(successFeedback);
    } finally {
      if (mounted) {
        setState(() {
          _transitioning = false;
        });
      }
    }
  }

  Future<void> _openEdit() async {
    if (_transitioning) {
      return;
    }

    final updated = await context.push<bool>(
      AppRoutes.quotesEdit(widget.quoteId),
    );

    if (updated == true && mounted) {
      QuoteListFeedbackPresenter.showSnackBar(QuoteListFeedback.updated);
    }
  }

  Future<void> _deleteQuote() async {
    if (_transitioning) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Excluir orçamento?'),
          content: const Text(
            'Esta ação remove o orçamento e todo o seu histórico. '
            'Não é possível desfazer. A exclusão é bloqueada se o orçamento '
            'estiver vinculado a contrato, fatura, lote operacional ou '
            'lançamento financeiro.',
          ),
          actions: [
            TextButton(
              key: const Key('quote_delete_dialog_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('quote_delete_dialog_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _transitioning = true;
    });

    try {
      final result = await ref
          .read(quotesProvider.notifier)
          .deleteQuote(widget.quoteId);

      if (!mounted) {
        return;
      }

      if (result.isDeleted) {
        QuoteListFeedbackPresenter.showSnackBar(QuoteListFeedback.deleted);
        QuotesNavigation.leaveQuoteDetail(context);
        return;
      }

      if (result.status == QuoteDeletionStatus.blocked) {
        QuoteListFeedbackPresenter.showText(
          QuoteListFeedbackPresenter.blockingDeletionMessage(
            result.blockReasons,
          ),
          isError: true,
        );
        return;
      }

      // notFound — the quote is already gone.
      QuotesNavigation.leaveQuoteDetail(context);
    } finally {
      if (mounted) {
        setState(() {
          _transitioning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final quotes = ref.watch(quotesProvider);
    Quote? quote;
    for (final item in quotes) {
      if (item.id == widget.quoteId) {
        quote = item;
        break;
      }
    }

    if (quote == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Voltar',
            onPressed: () => QuotesNavigation.leaveQuoteDetail(context),
          ),
          title: Text(
            'Orçamento',
            style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
          ),
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.white,
          elevation: 0,
        ),
        body: QuoteNotFoundState(
          onBack: () => QuotesNavigation.leaveQuoteDetail(context),
        ),
      );
    }

    final resolvedQuote = quote;
    final clientItems = QuoteDetailPresenter.clientItems(
      resolvedQuote.clientSnapshot,
    );
    final eventItems = QuoteDetailPresenter.eventItems(
      resolvedQuote.eventSnapshot,
    );
    final companyIssuerItems = resolvedQuote.companySnapshot == null
        ? const <QuoteDetailItem>[]
        : QuoteDetailPresenter.companyIssuerItems(
            resolvedQuote.companySnapshot!,
          );
    final internalNotes = resolvedQuote.internalNotes?.trim();
    // Garantias efetivas: vêm da fonte única [QuoteGuarantees] — o texto do
    // orçamento quando existe, senão os cards padrão do sistema, nunca os dois.
    // É o mesmo critério do PDF, para a visualização refletir o documento.
    final guaranteeItems = QuoteGuarantees.effectiveItems(
      resolvedQuote.guarantees,
    );

    return Scaffold(
      appBar: QuoteDetailPageHeader(
        number: resolvedQuote.number,
        onBack: () => QuotesNavigation.leaveQuoteDetail(context),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            key: const Key('quote_detail_scroll'),
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    QuoteSummaryCard(quote: resolvedQuote),
                    const SizedBox(height: 16),
                    QuoteLineItemsSection(items: resolvedQuote.items),
                    const SizedBox(height: 16),
                    QuoteFinancialSummary(
                      summary: QuoteFinancialSummaryData(
                        subtotalCents: resolvedQuote.subtotalCents,
                        discountCents: resolvedQuote.discountCents,
                        freightCents: resolvedQuote.freightCents,
                        totalCents: resolvedQuote.totalCents,
                      ),
                      paymentTerms: resolvedQuote.paymentTerms,
                      notes: resolvedQuote.notes,
                      showFreightOnlyWhenPresent: true,
                    ),
                    const SizedBox(height: 16),
                    QuoteDetailSection(title: 'Cliente', items: clientItems),
                    if (eventItems.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      QuoteDetailSection(title: 'Evento', items: eventItems),
                    ],
                    if (companyIssuerItems.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      QuoteDetailSection(
                        key: const Key('quote_company_issuer_section'),
                        title: 'Empresa emissora',
                        items: companyIssuerItems,
                      ),
                    ] else ...[
                      const SizedBox(height: 16),
                      const QuoteCompanySnapshotMissingNotice(),
                    ],
                    if (internalNotes != null && internalNotes.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      QuoteDetailSection(
                        title: 'Observações internas',
                        items: [
                          QuoteDetailItem(
                            label: 'Uso interno',
                            value: internalNotes,
                          ),
                        ],
                        footer: Row(
                          children: [
                            const Icon(
                              Icons.lock_outline,
                              size: 16,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Não aparece em PDF, contrato ou materiais '
                                'compartilhados com o cliente.',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    QuoteDetailSection(
                      key: const Key('quote_guarantees_section'),
                      title: 'Garantias',
                      items: [
                        for (final (title, body) in guaranteeItems)
                          QuoteDetailItem(
                            // O texto do orçamento é a própria garantia, sem
                            // descrição; os cards do sistema têm título e corpo.
                            label: body.isEmpty ? 'Garantia' : title,
                            value: body.isEmpty ? title : body,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    QuotePdfActionsSection(quote: resolvedQuote),
                    const SizedBox(height: 16),
                    QuoteLinkedModulesSection(quoteId: resolvedQuote.id),
                    const SizedBox(height: 16),
                    QuoteOperationSection(quote: resolvedQuote),
                    const SizedBox(height: 24),
                    QuoteStatusActions(
                      quote: resolvedQuote,
                      transitioning: _transitioning,
                      onEdit: resolvedQuote.status == QuoteStatus.draft
                          ? _openEdit
                          : null,
                      onReviseEventData:
                          resolvedQuote.status == QuoteStatus.approved
                          ? _openEdit
                          : null,
                      onMarkAsSent: resolvedQuote.status == QuoteStatus.draft
                          ? () => _transitionStatus(
                              target: QuoteStatus.sent,
                              dialogTitle: 'Marcar orçamento como enviado?',
                              dialogContent:
                                  'O orçamento será registrado como enviado. '
                                  'Esta ação não envia e-mail nem WhatsApp.',
                              successFeedback: QuoteListFeedback.markedAsSent,
                            )
                          : null,
                      onApprove: resolvedQuote.status == QuoteStatus.sent
                          ? () => _transitionStatus(
                              target: QuoteStatus.approved,
                              dialogTitle: 'Aprovar orçamento?',
                              dialogContent:
                                  'O orçamento será marcado como aprovado. '
                                  'Nenhum contrato será gerado automaticamente.',
                              successFeedback: QuoteListFeedback.approved,
                            )
                          : null,
                      onReject: resolvedQuote.status == QuoteStatus.sent
                          ? () => _transitionStatus(
                              target: QuoteStatus.rejected,
                              dialogTitle: 'Recusar orçamento?',
                              dialogContent:
                                  'O orçamento será marcado como recusado.',
                              successFeedback: QuoteListFeedback.rejected,
                            )
                          : null,
                      onReopenForEditing:
                          resolvedQuote.status == QuoteStatus.approved
                          ? () => _transitionStatus(
                              target: QuoteStatus.draft,
                              dialogTitle: 'Reabrir orçamento para edição?',
                              dialogContent:
                                  'Ao reabrir, este orçamento voltará para '
                                  'Rascunho e deverá ser enviado e aprovado '
                                  'novamente.',
                              successFeedback:
                                  QuoteListFeedback.reopenedForEditing,
                            )
                          : null,
                      onGenerateContract:
                          resolvedQuote.status == QuoteStatus.approved
                          ? () => context.push(
                              AppRoutes.quotesContracts(widget.quoteId),
                            )
                          : null,
                      onCancel:
                          resolvedQuote.status == QuoteStatus.draft ||
                              resolvedQuote.status == QuoteStatus.sent ||
                              resolvedQuote.status == QuoteStatus.approved
                          ? () => _transitionStatus(
                              target: QuoteStatus.cancelled,
                              dialogTitle: 'Cancelar orçamento?',
                              dialogContent:
                                  'O orçamento será marcado como cancelado.',
                              successFeedback: QuoteListFeedback.cancelled,
                            )
                          : null,
                    ),
                    const SizedBox(height: 16),
                    QuoteStatusHistoryList(
                      entries: resolvedQuote.statusHistory,
                    ),
                    const SizedBox(height: 16),
                    QuoteDeleteAction(
                      onDelete: _deleteQuote,
                      disabled: _transitioning,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
