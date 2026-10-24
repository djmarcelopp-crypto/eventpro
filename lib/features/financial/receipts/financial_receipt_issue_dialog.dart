import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../catalog/utils/brazilian_currency_input_formatter.dart';
import '../../quotes/providers/quotes_provider.dart';
import '../../quotes/utils/quote_money_display.dart';
import '../../settings/providers/company_profile_provider.dart';
import '../financial_feedback.dart';
import '../models/financial_entry.dart';
import '../models/financial_receipt.dart';
import '../models/financial_receipt_draft.dart';
import '../models/financial_receipt_eligibility.dart';
import '../models/financial_receipt_payment_method.dart';
import '../providers/financial_entries_provider.dart';
import '../providers/financial_receipts_provider.dart';
import '../utils/financial_receipt_context_builder.dart';
import '../utils/financial_receipt_date_formatter.dart';
import '../utils/financial_receipt_service.dart';
import '../widgets/financial_palette.dart';

/// Abre o formulário de emissão de recibo para [entryId].
///
/// Retorna o recibo emitido quando a emissão conclui, ou `null` se o usuário
/// fechar o formulário. A navegação para a pré-visualização fica com o
/// chamador.
Future<FinancialReceipt?> showFinancialReceiptIssueDialog(
  BuildContext context, {
  required String entryId,
}) {
  return showDialog<FinancialReceipt>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => FinancialReceiptIssueDialog(entryId: entryId),
  );
}

class FinancialReceiptIssueDialog extends ConsumerStatefulWidget {
  const FinancialReceiptIssueDialog({super.key, required this.entryId});

  final String entryId;

  @override
  ConsumerState<FinancialReceiptIssueDialog> createState() =>
      _FinancialReceiptIssueDialogState();
}

class _FinancialReceiptIssueDialogState
    extends ConsumerState<FinancialReceiptIssueDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _payerController = TextEditingController();
  final _payerDocumentController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _placeController = TextEditingController();

  FinancialReceiptPaymentMethod? _paymentMethod;
  FinancialReceiptEligibility? _eligibility;
  FinancialReceiptContext? _context;
  var _isLoading = true;
  var _isSubmitting = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepare());
  }

  @override
  void dispose() {
    _amountController.dispose();
    _payerController.dispose();
    _payerDocumentController.dispose();
    _descriptionController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    final entry = ref
        .read(financialEntriesProvider)
        .value
        ?.where((item) => item.id == widget.entryId)
        .firstOrNull;
    if (entry == null) {
      setState(() {
        _isLoading = false;
        _loadError = FinancialReceiptService.notFoundMessage;
      });
      return;
    }

    final quotes = ref.read(quotesProvider);
    final quote = entry.quoteId == null
        ? null
        : quotes.where((item) => item.id == entry.quoteId).firstOrNull;
    final context = FinancialReceiptContextBuilder.build(
      entry: entry,
      companyProfile: ref.read(companyProfileProvider),
      quote: quote,
    );
    final eligibility = await ref
        .read(financialReceiptsProvider.notifier)
        .eligibilityFor(entry);

    if (!mounted) {
      return;
    }

    _amountController.text = QuoteMoneyDisplay.formatForInput(
      eligibility.remainingCents,
    );
    _payerController.text = context.snapshot.payerName;
    _payerDocumentController.text = context.snapshot.payerDocument ?? '';
    _descriptionController.text = context.snapshot.serviceDescription;
    _placeController.text = context.snapshot.issuedPlace ?? '';

    setState(() {
      _context = context;
      _eligibility = eligibility;
      _isLoading = false;
    });
  }

  FinancialEntry? get _entry => ref
      .read(financialEntriesProvider)
      .value
      ?.where((item) => item.id == widget.entryId)
      .firstOrNull;

  Future<void> _submit() async {
    if (_isSubmitting) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final receivedCents = QuoteMoneyDisplay.parseToCents(
      _amountController.text,
    );
    if (receivedCents == null) {
      return;
    }

    final receiptContext = _context;
    if (receiptContext == null) {
      return;
    }

    setState(() => _isSubmitting = true);

    final draft = FinancialReceiptDraft(
      entryId: widget.entryId,
      receivedAmountCents: receivedCents,
      paymentMethod: _paymentMethod,
      snapshot: receiptContext.snapshot.copyWith(
        payerName: _payerController.text.trim(),
        payerDocument: _payerDocumentController.text.trim().isEmpty
            ? null
            : _payerDocumentController.text.trim(),
        serviceDescription: _descriptionController.text.trim(),
        issuedPlace: _placeController.text.trim().isEmpty
            ? null
            : _placeController.text.trim(),
      ),
    );

    final result = await ref
        .read(financialReceiptsProvider.notifier)
        .issue(draft);

    if (!mounted) {
      return;
    }

    setState(() => _isSubmitting = false);

    if (!result.isSuccess) {
      FinancialFeedbackPresenter.showError(
        result.errors.isEmpty
            ? 'Não foi possível emitir o recibo.'
            : result.errors.first,
      );
      return;
    }

    Navigator.of(context).pop(result.receipt);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      key: const Key('financial_receipt_issue_dialog'),
      backgroundColor: FinancialPalette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: FinancialPalette.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _isLoading
              ? const SizedBox(
                  height: 220,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                    ),
                  ),
                )
              : SingleChildScrollView(child: _buildContent()),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final entry = _entry;
    final eligibility = _eligibility;
    final receiptContext = _context;

    if (entry == null || eligibility == null || receiptContext == null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Emitir recibo'),
          const SizedBox(height: 16),
          Text(
            _loadError ?? FinancialReceiptService.notFoundMessage,
            key: const Key('financial_receipt_issue_error'),
            style: AppTextStyles.bodyLarge.copyWith(color: AppColors.error),
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar'),
            ),
          ),
        ],
      );
    }

    if (!eligibility.canIssue) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Emitir recibo'),
          const SizedBox(height: 16),
          _BlockedNotice(reason: eligibility.blockedReason ?? ''),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('financial_receipt_issue_close_button'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar'),
            ),
          ),
        ],
      );
    }

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('Emitir recibo'),
          const SizedBox(height: 6),
          Text(
            'Documento de pagamento — não é nota fiscal.',
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          _EntrySummary(entry: entry, eligibility: eligibility),
          if (!receiptContext.providerConfigured) ...[
            const SizedBox(height: 12),
            _BlockedNotice(
              reason:
                  'Complete o cadastro da empresa (nome) antes de emitir o '
                  'recibo.',
            ),
          ] else if (receiptContext.missingFields.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Dados ausentes no cadastro: '
              '${receiptContext.missingFields.join(', ')}. O recibo será '
              'emitido sem esses campos — nada será inventado.',
              key: const Key('financial_receipt_missing_fields_notice'),
              style: AppTextStyles.caption.copyWith(
                color: FinancialPalette.pending,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppTextField(
            key: const Key('financial_receipt_amount'),
            label: 'Valor recebido',
            controller: _amountController,
            enabled: !_isSubmitting,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [BrazilianCurrencyInputFormatter()],
            validator: (value) {
              final cents = QuoteMoneyDisplay.parseToCents(value);
              if (cents == null) {
                return 'Informe um valor válido.';
              }
              if (cents > eligibility.remainingCents) {
                return 'O valor não pode ser maior que o saldo restante.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<FinancialReceiptPaymentMethod?>(
            key: const Key('financial_receipt_payment_method'),
            initialValue: _paymentMethod,
            dropdownColor: FinancialPalette.cardRaised,
            decoration: const InputDecoration(labelText: 'Forma de pagamento'),
            items: [
              const DropdownMenuItem<FinancialReceiptPaymentMethod?>(
                value: null,
                child: Text('Não informar'),
              ),
              for (final method in FinancialReceiptPaymentMethod.values)
                DropdownMenuItem<FinancialReceiptPaymentMethod?>(
                  value: method,
                  child: Text(method.label),
                ),
            ],
            onChanged: _isSubmitting
                ? null
                : (value) => setState(() => _paymentMethod = value),
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const Key('financial_receipt_payer'),
            label: 'Pagador',
            controller: _payerController,
            enabled: !_isSubmitting,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Informe o nome do pagador.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const Key('financial_receipt_payer_document'),
            label: 'CPF/CNPJ do pagador (opcional)',
            controller: _payerDocumentController,
            enabled: !_isSubmitting,
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const Key('financial_receipt_service'),
            label: 'Serviço prestado',
            controller: _descriptionController,
            enabled: !_isSubmitting,
            maxLines: 2,
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Informe a descrição do serviço.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const Key('financial_receipt_place'),
            label: 'Local de emissão (opcional)',
            controller: _placeController,
            enabled: !_isSubmitting,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('financial_receipt_cancel_button'),
                  onPressed: _isSubmitting
                      ? null
                      : () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  key: const Key('financial_receipt_confirm_button'),
                  label: 'Emitir recibo',
                  isLoading: _isSubmitting,
                  onPressed: receiptContext.providerConfigured
                      ? _submit
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _title(String text) {
    return Text(
      text,
      style: AppTextStyles.headlineMedium.copyWith(
        fontSize: 20,
        color: FinancialPalette.textPrimary,
      ),
    );
  }
}

class _EntrySummary extends StatelessWidget {
  const _EntrySummary({required this.entry, required this.eligibility});

  final FinancialEntry entry;
  final FinancialReceiptEligibility eligibility;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: FinancialPalette.cardRaised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FinancialPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.description,
            style: AppTextStyles.titleMedium.copyWith(
              fontSize: 14,
              color: FinancialPalette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          _summaryRow('Valor do lançamento', entry.amountCents),
          _summaryRow('Já recebido em recibos', eligibility.alreadyReceivedCents),
          _summaryRow(
            'Saldo para receber',
            eligibility.remainingCents,
            highlight: true,
          ),
          const SizedBox(height: 4),
          Text(
            'Data do lançamento: '
            '${FinancialReceiptDateFormatter.shortDate(entry.date)}',
            style: AppTextStyles.caption.copyWith(
              color: FinancialPalette.textSecondary,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, int cents, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.caption.copyWith(
                color: FinancialPalette.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          Text(
            QuoteMoneyDisplay.format(cents),
            style: AppTextStyles.bodyMedium.copyWith(
              fontSize: 12.5,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
              color: highlight
                  ? FinancialPalette.gold
                  : FinancialPalette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockedNotice extends StatelessWidget {
  const _BlockedNotice({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('financial_receipt_blocked_notice'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              reason,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.error,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
