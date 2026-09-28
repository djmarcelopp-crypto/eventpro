import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../quotes/utils/quote_money_display.dart';
import 'billing_feedback.dart';
import 'models/invoice.dart';
import 'models/invoice_item_input.dart';
import 'models/invoice_status.dart';
import 'models/invoice_type.dart';
import 'models/invoice_workflow_summary.dart';
import 'providers/invoice_financial_summary_provider.dart';
import 'providers/invoice_workflow_provider.dart';
import 'providers/quote_invoice_provider.dart';

class QuoteInvoicesScreen extends ConsumerWidget {
  const QuoteInvoicesScreen({super.key, required this.quoteId});

  final String quoteId;

  Future<void> _generate(BuildContext context, WidgetRef ref) async {
    final values = await showDialog<_QuoteInvoiceGenerateValues>(
      context: context,
      builder: (context) => const _QuoteInvoiceGenerateDialog(),
    );
    if (values == null || !context.mounted) return;

    final quantity = double.tryParse(values.quantityText.replaceAll(',', '.'));
    final unitPrice = QuoteMoneyDisplay.parseNonNegativeCents(values.priceText);
    if (quantity == null || unitPrice == null) {
      BillingFeedbackPresenter.showError('Verifique quantidade e preço');
      return;
    }

    final result = await ref
        .read(quoteInvoiceProvider(quoteId).notifier)
        .generate(
          type: InvoiceType.service,
          items: [
            InvoiceItemInput(
              description: values.description,
              quantity: quantity,
              unitPriceCents: unitPrice,
            ),
          ],
        );
    if (!context.mounted) return;
    if (result.isSuccess) {
      BillingFeedbackPresenter.showSnackBar(BillingFeedback.invoiceIssued);
    } else {
      BillingFeedbackPresenter.showError(
        BillingFeedbackPresenter.invoiceWriteError(result),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(quoteInvoiceProvider(quoteId));
    final summaryAsync = ref.watch(quoteInvoiceSummaryProvider(quoteId));
    final financialAsync = ref.watch(invoiceFinancialSummaryProvider(quoteId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Faturamentos do orçamento'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        actions: [
          TextButton.icon(
            key: const Key('quote_invoice_generate'),
            onPressed: () => _generate(context, ref),
            icon: const Icon(Icons.add),
            label: const Text('Novo faturamento'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          final summary = summaryAsync.value;
          final financial = financialAsync.value;
          return ListView(
            key: const Key('quote_invoice_list'),
            padding: const EdgeInsets.all(24),
            children: [
              AppCard(
                key: const Key('quote_invoice_summary_status'),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status atual: ${summary?.latestStatus?.label ?? 'Nenhum'}',
                      style: AppTextStyles.titleMedium,
                    ),
                    if (financial != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Faturado: ${QuoteMoneyDisplay.format(financial.totalBilledCents)} · '
                        'Pago: ${QuoteMoneyDisplay.format(financial.totalPaidCents)} · '
                        'Pendente: ${QuoteMoneyDisplay.format(financial.totalPendingCents)}',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (items.isEmpty)
                const Text('Nenhum faturamento associado a este orçamento.')
              else
                for (final item in items) ...[
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: InkWell(
                                key: Key('quote_invoice_open_${item.id}'),
                                onTap: () => context.push(
                                  AppRoutes.invoiceDetail(item.id),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.invoiceNumber,
                                      style: AppTextStyles.titleMedium,
                                    ),
                                    Text('Status: ${item.status.label}'),
                                    Text(
                                      'Subtotal ${QuoteMoneyDisplay.format(item.subtotalCents)} · '
                                      'Impostos ${QuoteMoneyDisplay.format(item.taxCents)} · '
                                      'Desconto ${QuoteMoneyDisplay.format(item.discountCents)} · '
                                      'Total ${QuoteMoneyDisplay.format(item.totalCents)}',
                                      style: AppTextStyles.caption,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Ações de gerenciamento (editar/excluir/estornar).
                            // Ficam separadas das ações de fluxo (emitir/pagar/
                            // cancelar) abaixo: o fluxo é o caminho feliz e
                            // segue visível; estas são pontuais e ficam atrás
                            // do menu para não competir com ele.
                            Builder(
                              builder: (context) {
                                final workflow = ref
                                    .watch(
                                      invoiceWorkflowSummaryProvider(item.id),
                                    )
                                    .value;
                                return _InvoiceActionsMenu(
                                  invoice: item,
                                  summary: workflow,
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Builder(
                          builder: (context) {
                            final workflow = ref
                                .watch(invoiceWorkflowSummaryProvider(item.id))
                                .value;
                            return Wrap(
                              spacing: 8,
                              children: [
                                if (workflow?.canIssue ?? false)
                                  TextButton(
                                    key: Key('quote_invoice_issue_${item.id}'),
                                    onPressed: () async {
                                      final result = await ref
                                          .read(
                                            quoteInvoiceProvider(
                                              quoteId,
                                            ).notifier,
                                          )
                                          .issue(item.id);
                                      if (result.isSuccess) {
                                        BillingFeedbackPresenter.showSnackBar(
                                          BillingFeedback.invoiceIssued,
                                        );
                                      }
                                    },
                                    child: const Text('Emitir'),
                                  ),
                                if (workflow?.canMarkPaid ?? false)
                                  TextButton(
                                    key: Key('quote_invoice_pay_${item.id}'),
                                    onPressed: () async {
                                      final result = await ref
                                          .read(
                                            quoteInvoiceProvider(
                                              quoteId,
                                            ).notifier,
                                          )
                                          .registerPayment(item.id);
                                      if (result.isSuccess) {
                                        BillingFeedbackPresenter.showSnackBar(
                                          BillingFeedback.invoicePaid,
                                        );
                                      }
                                    },
                                    child: const Text('Pagar'),
                                  ),
                                if (workflow?.canCancel ?? false)
                                  TextButton(
                                    key: Key('quote_invoice_cancel_${item.id}'),
                                    onPressed: () async {
                                      final result = await ref
                                          .read(
                                            quoteInvoiceProvider(
                                              quoteId,
                                            ).notifier,
                                          )
                                          .cancel(item.id);
                                      if (result.isSuccess) {
                                        BillingFeedbackPresenter.showSnackBar(
                                          BillingFeedback.invoiceCancelled,
                                        );
                                      }
                                    },
                                    child: const Text('Cancelar'),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
      ),
    );
  }
}

/// Management actions for a quote-scoped invoice card, grouped behind a `⋮`
/// menu so the card's primary flow (emitir/pagar/cancelar) keeps the visual
/// focus.
///
/// Every entry is gated by [InvoiceWorkflowSummary] — the same single source
/// of truth used by the Detail screen — so this widget never re-derives
/// lifecycle policy. When no management action applies the trigger is hidden
/// entirely, rather than rendering a menu that opens empty.
class _InvoiceActionsMenu extends ConsumerWidget {
  const _InvoiceActionsMenu({required this.invoice, required this.summary});

  final Invoice invoice;
  final InvoiceWorkflowSummary? summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = summary?.canEdit ?? false;
    final canDelete = summary?.canDelete ?? false;
    final canReverse = summary?.canReverse ?? false;
    if (!canEdit && !canDelete && !canReverse) {
      return const SizedBox.shrink();
    }

    return PopupMenuButton<_InvoiceCardAction>(
      key: Key('quote_invoice_actions_${invoice.id}'),
      tooltip: 'Ações',
      icon: const Icon(Icons.more_vert),
      onSelected: (action) {
        switch (action) {
          case _InvoiceCardAction.edit:
            context.push(AppRoutes.invoiceEdit(invoice.id));
          case _InvoiceCardAction.reverse:
            _confirmReverseInvoice(context, ref, invoice);
          case _InvoiceCardAction.delete:
            _confirmDeleteInvoice(context, ref, invoice);
        }
      },
      itemBuilder: (context) => [
        if (canEdit)
          PopupMenuItem(
            key: Key('quote_invoice_action_edit_${invoice.id}'),
            value: _InvoiceCardAction.edit,
            child: const _InvoiceActionRow(
              icon: Icons.edit_outlined,
              label: 'Editar',
            ),
          ),
        // Estornar antes de Excluir: é o caminho seguro para desfazer um
        // pagamento, enquanto excluir só remove registros sem impacto
        // financeiro.
        if (canReverse)
          PopupMenuItem(
            key: Key('quote_invoice_action_reverse_${invoice.id}'),
            value: _InvoiceCardAction.reverse,
            child: const _InvoiceActionRow(
              icon: Icons.replay,
              label: 'Estornar',
              color: AppColors.warning,
            ),
          ),
        if (canDelete)
          PopupMenuItem(
            key: Key('quote_invoice_action_delete_${invoice.id}'),
            value: _InvoiceCardAction.delete,
            child: const _InvoiceActionRow(
              icon: Icons.delete_outline,
              label: 'Excluir',
              color: AppColors.error,
            ),
          ),
      ],
    );
  }
}

enum _InvoiceCardAction { edit, reverse, delete }

class _InvoiceActionRow extends StatelessWidget {
  const _InvoiceActionRow({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Text(label, style: color == null ? null : TextStyle(color: color)),
      ],
    );
  }
}

/// Confirma o estorno de uma fatura paga. Delega ao fluxo auditado de
/// reversão (fatura + receita originais preservadas, lançamento
/// compensatório criado no Financeiro).
Future<void> _confirmReverseInvoice(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice,
) async {
  final quoteId = invoice.quoteId;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Estornar pagamento'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estornar o pagamento de "${invoice.invoiceNumber}" no valor '
              'de ${QuoteMoneyDisplay.format(invoice.totalCents)}?',
            ),
            const SizedBox(height: 12),
            const Text(
              'Impacto no Financeiro: será criada uma movimentação '
              'compensatória de mesmo valor — o resultado líquido fica zero. '
              'A fatura e a receita original não serão apagadas: todo o '
              'histórico será preservado.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const Key('quote_invoice_reverse_confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.warning),
            child: const Text('Estornar pagamento'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;

  final result = await ref
      .read(quoteInvoiceProvider(quoteId).notifier)
      .reverse(invoice.id);
  if (!context.mounted) return;

  if (result.isSuccess) {
    BillingFeedbackPresenter.showSnackBar(BillingFeedback.invoiceReversed);
  } else {
    BillingFeedbackPresenter.showError(
      BillingFeedbackPresenter.invoiceWriteError(result),
    );
  }
}

/// Confirma a exclusão definitiva de uma fatura sem impacto financeiro.
/// O domínio recusa `paid`/`reversed`, portanto este diálogo só é alcançável
/// para `draft`/`issued`/`cancelled`.
Future<void> _confirmDeleteInvoice(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice,
) async {
  final quoteId = invoice.quoteId;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Excluir faturamento'),
        content: Text(
          'Excluir definitivamente "${invoice.invoiceNumber}"? '
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Voltar'),
          ),
          TextButton(
            key: const Key('quote_invoice_delete_confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Excluir'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;

  final result = await ref
      .read(quoteInvoiceProvider(quoteId).notifier)
      .delete(invoice.id);
  if (!context.mounted) return;

  if (result.isSuccess) {
    BillingFeedbackPresenter.showSnackBar(BillingFeedback.invoiceDeleted);
  } else {
    BillingFeedbackPresenter.showError(
      BillingFeedbackPresenter.invoiceWriteError(result),
    );
  }
}

class _QuoteInvoiceGenerateValues {
  const _QuoteInvoiceGenerateValues({
    required this.description,
    required this.quantityText,
    required this.priceText,
  });

  final String description;
  final String quantityText;
  final String priceText;
}

class _QuoteInvoiceGenerateDialog extends StatefulWidget {
  const _QuoteInvoiceGenerateDialog();

  @override
  State<_QuoteInvoiceGenerateDialog> createState() =>
      _QuoteInvoiceGenerateDialogState();
}

class _QuoteInvoiceGenerateDialogState
    extends State<_QuoteInvoiceGenerateDialog> {
  late final TextEditingController _descriptionController;
  late final TextEditingController _quantityController;
  late final TextEditingController _priceController;

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController(text: 'Serviço');
    _quantityController = TextEditingController(text: '1');
    _priceController = TextEditingController();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Gerar faturamento'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('quote_invoice_form_description'),
              controller: _descriptionController,
              decoration: const InputDecoration(labelText: 'Descrição'),
            ),
            TextField(
              key: const Key('quote_invoice_form_quantity'),
              controller: _quantityController,
              decoration: const InputDecoration(labelText: 'Quantidade'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            TextField(
              key: const Key('quote_invoice_form_price'),
              controller: _priceController,
              decoration: const InputDecoration(labelText: 'Preço unitário'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(
          key: const Key('quote_invoice_form_save'),
          onPressed: () {
            Navigator.pop(
              context,
              _QuoteInvoiceGenerateValues(
                description: _descriptionController.text,
                quantityText: _quantityController.text,
                priceText: _priceController.text,
              ),
            );
          },
          child: const Text('Gerar'),
        ),
      ],
    );
  }
}
