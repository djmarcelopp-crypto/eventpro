import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_date_field.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../quotes/utils/quote_money_display.dart';
import 'billing_feedback.dart';
import 'models/invoice_item.dart';
import 'models/invoice_item_input.dart';
import 'models/invoice_status.dart';
import 'models/invoice_type.dart';
import 'providers/invoice_financial_summary_provider.dart';
import 'providers/invoice_provider.dart';
import 'providers/quote_invoice_provider.dart';

/// Edits an editable invoice (`draft` or `issued`): type, line items, taxes,
/// discount, due date and notes.
///
/// Read-only document fields (invoice number and its linked quote) are shown
/// but not editable. From `paid` onward the document is immutable and never
/// reaches this screen — the Detail only offers "Editar" while
/// [InvoiceWorkflowSummary.canEdit] is true.
class EditInvoiceScreen extends ConsumerStatefulWidget {
  const EditInvoiceScreen({super.key, required this.invoiceId});

  final String invoiceId;

  @override
  ConsumerState<EditInvoiceScreen> createState() => _EditInvoiceScreenState();
}

class _EditableItemRow {
  _EditableItemRow({
    required this.descriptionController,
    required this.quantityController,
    required this.unitPriceController,
  });

  final TextEditingController descriptionController;
  final TextEditingController quantityController;
  final TextEditingController unitPriceController;
}

class _EditInvoiceScreenState extends ConsumerState<EditInvoiceScreen> {
  final List<_EditableItemRow> _rows = [];

  /// Due date is optional and free-form on purpose: invoices are back-dated
  /// and post-dated in practice, so the window is deliberately wide (5 years
  /// either way) instead of anchored to "today" like agenda/event fields.
  DateTime get _dueDateFirstDate => DateTime(DateTime.now().year - 5);
  DateTime get _dueDateLastDate => DateTime(DateTime.now().year + 5);
  DateTime get _dueDateInitialPickerDate => DateTime.now();
  final TextEditingController _taxController = TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  InvoiceType _type = InvoiceType.service;
  DateTime? _dueDate;
  var _loading = true;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.descriptionController.dispose();
      row.quantityController.dispose();
      row.unitPriceController.dispose();
    }
    _taxController.dispose();
    _discountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final invoice = ref
        .read(invoiceProvider)
        .value
        ?.where((item) => item.id == widget.invoiceId)
        .firstOrNull;
    final items = await ref
        .read(invoiceProvider.notifier)
        .loadItems(widget.invoiceId);
    if (!mounted || invoice == null) return;

    setState(() {
      _type = invoice.type;
      _taxController.text = QuoteMoneyDisplay.formatForInput(invoice.taxCents);
      _discountController.text = QuoteMoneyDisplay.formatForInput(
        invoice.discountCents,
      );
      _notesController.text = invoice.notes;
      _dueDate = invoice.dueDate;
      _rows
        ..clear()
        ..addAll(items.map(_rowFromItem));
      _loading = false;
    });
  }

  _EditableItemRow _rowFromItem(InvoiceItem item) {
    final quantity = item.quantity == item.quantity.truncateToDouble()
        ? item.quantity.toInt().toString()
        : item.quantity.toString().replaceAll('.', ',');
    return _EditableItemRow(
      descriptionController: TextEditingController(text: item.description),
      quantityController: TextEditingController(text: quantity),
      unitPriceController: TextEditingController(
        text: QuoteMoneyDisplay.formatForInput(item.unitPriceCents),
      ),
    );
  }

  void _addRow() {
    setState(() {
      _rows.add(
        _EditableItemRow(
          descriptionController: TextEditingController(),
          quantityController: TextEditingController(text: '1'),
          unitPriceController: TextEditingController(),
        ),
      );
    });
  }

  void _removeRow(int index) {
    if (_rows.length == 1) return; // at least one item is required
    setState(() {
      final removed = _rows.removeAt(index);
      removed.descriptionController.dispose();
      removed.quantityController.dispose();
      removed.unitPriceController.dispose();
    });
  }

  Future<void> _save() async {
    final items = <InvoiceItemInput>[];
    for (final row in _rows) {
      final quantity = double.tryParse(
        row.quantityController.text.replaceAll(',', '.'),
      );
      final unitPrice = QuoteMoneyDisplay.parseToCents(
        row.unitPriceController.text,
      );
      if (row.descriptionController.text.trim().isEmpty ||
          quantity == null ||
          quantity <= 0 ||
          unitPrice == null ||
          unitPrice <= 0) {
        BillingFeedbackPresenter.showError(
          'Verifique a descrição e os valores de cada item',
        );
        return;
      }
      items.add(
        InvoiceItemInput(
          description: row.descriptionController.text,
          quantity: quantity,
          unitPriceCents: unitPrice,
        ),
      );
    }

    final tax = QuoteMoneyDisplay.parseNonNegativeCents(_taxController.text);
    final discount = QuoteMoneyDisplay.parseNonNegativeCents(
      _discountController.text,
    );
    if (tax == null || discount == null) {
      BillingFeedbackPresenter.showError('Verifique impostos e desconto');
      return;
    }

    setState(() => _saving = true);
    final result = await ref
        .read(invoiceProvider.notifier)
        .editInvoice(
          id: widget.invoiceId,
          type: _type,
          items: items,
          dueDate: _dueDate,
          clearDueDate: _dueDate == null,
          taxCents: tax,
          discountCents: discount,
          notes: _notesController.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);

    if (result.isSuccess) {
      BillingFeedbackPresenter.showSnackBar(BillingFeedback.invoiceUpdated);
      // `editInvoice` invalida as visões do orçamento. Enquanto a tela do
      // orçamento está abaixo na pilha e a tela de edição está por cima, o
      // Riverpod mantém as subscriptions dela em pausa (TickerMode); a
      // invalidação fica PENDENTE e é drenada durante o build da transição de
      // volta, disparando "setState() called during build". Forçar o refresh
      // aqui drena a invalidação antes de navegar.
      final quoteId = result.invoice!.quoteId;
      await ref.read(quoteInvoiceProvider(quoteId).future);
      await ref.read(invoiceFinancialSummaryProvider(quoteId).future);
      if (!mounted) return;
      context.pop();
    } else {
      BillingFeedbackPresenter.showError(
        BillingFeedbackPresenter.invoiceWriteError(result),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = ref
        .watch(invoiceProvider)
        .value
        ?.firstWhere(
          (item) => item.id == widget.invoiceId,
          orElse: () =>
              throw StateError('Invoice not loaded: ${widget.invoiceId}'),
        );

    if (_loading ||
        invoice == null ||
        (invoice.status != InvoiceStatus.draft &&
            invoice.status != InvoiceStatus.issued)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar faturamento')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Editar faturamento'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Número: ${invoice.invoiceNumber}'),
                const SizedBox(height: 4),
                Text('Orçamento: ${invoice.quoteId}'),
                Text('Status: ${invoice.status.label}'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Dados', style: AppTextStyles.titleMedium),
          const SizedBox(height: 12),
          DropdownButtonFormField<InvoiceType>(
            key: const Key('edit_invoice_form_type'),
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Tipo'),
            items: [
              for (final type in InvoiceType.values)
                DropdownMenuItem(value: type, child: Text(type.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _type = value);
            },
          ),
          const SizedBox(height: 12),
          AppDateField(
            fieldKey: const Key('edit_invoice_form_due_date'),
            label: 'Vencimento',
            hint: 'DD/MM/AAAA',
            value: _dueDate,
            onChanged: (value) => setState(() => _dueDate = value),
            firstDate: _dueDateFirstDate,
            lastDate: _dueDateLastDate,
            initialPickerDate: _dueDateInitialPickerDate,
          ),
          const SizedBox(height: 24),
          Text('Itens', style: AppTextStyles.titleMedium),
          const SizedBox(height: 8),
          for (var index = 0; index < _rows.length; index++) ...[
            _buildItemCard(index),
            const SizedBox(height: 8),
          ],
          TextButton.icon(
            key: const Key('edit_invoice_add_item'),
            onPressed: _addRow,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar item'),
          ),
          const SizedBox(height: 24),
          AppTextField(
            key: const Key('edit_invoice_form_tax'),
            label: 'Impostos',
            controller: _taxController,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const Key('edit_invoice_form_discount'),
            label: 'Desconto',
            controller: _discountController,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          AppTextField(
            key: const Key('edit_invoice_form_notes'),
            label: 'Observações',
            controller: _notesController,
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            key: const Key('edit_invoice_form_save'),
            label: _saving ? 'Salvando...' : 'Salvar alterações',
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(int index) {
    final row = _rows[index];
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item ${index + 1}',
                  style: AppTextStyles.titleSmall,
                ),
              ),
              IconButton(
                key: Key('edit_invoice_remove_item_$index'),
                tooltip: 'Remover item',
                icon: const Icon(Icons.close),
                onPressed: _rows.length == 1 ? null : () => _removeRow(index),
              ),
            ],
          ),
          AppTextField(
            key: Key('edit_invoice_item_description_$index'),
            label: 'Descrição',
            controller: row.descriptionController,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  key: Key('edit_invoice_item_quantity_$index'),
                  label: 'Quantidade',
                  controller: row.quantityController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: AppTextField(
                  key: Key('edit_invoice_item_unit_price_$index'),
                  label: 'Preço unitário',
                  controller: row.unitPriceController,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
