import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../quotes/models/quote.dart';
import 'package:eventpro/features/quotes/utils/quote_date_formatter.dart';
import '../contracts_feedback.dart';
import '../providers/contract_provider.dart';
import '../providers/contract_template_provider.dart';

/// Bottom sheet listing approved quotes that are eligible to generate a new
/// contract (i.e. without an active/valid contract already linked).
///
/// Selecting a quote opens the template picker and **generates the contract
/// immediately** (guarding the same business rules as [ContractService.create]).
/// On success the sheet closes so the contracts list reflects the new record.
class ApprovedQuotesPickerSheet extends ConsumerStatefulWidget {
  const ApprovedQuotesPickerSheet({super.key, required this.quotes});

  final List<Quote> quotes;

  static Future<void> show(BuildContext context, List<Quote> quotes) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => ApprovedQuotesPickerSheet(quotes: quotes),
    );
  }

  @override
  ConsumerState<ApprovedQuotesPickerSheet> createState() =>
      _ApprovedQuotesPickerSheetState();
}

class _ApprovedQuotesPickerSheetState
    extends ConsumerState<ApprovedQuotesPickerSheet> {
  bool _generating = false;

  Future<void> _generateContract(Quote quote) async {
    if (_generating) {
      return;
    }

    final context = this.context;
    final templates = (ref.read(contractTemplateProvider).value ?? const [])
        .where((template) => template.active)
        .toList();

    String? templateId = templates.isEmpty ? null : templates.first.id;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Gerar contrato'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Orçamento: ${quote.number}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (templates.isEmpty)
                    const Text(
                      'Nenhum modelo ativo. O contrato será gerado sem modelo.',
                    )
                  else
                    DropdownButtonFormField<String?>(
                      key: const Key('approved_quote_pick_template'),
                      initialValue: templateId,
                      decoration: const InputDecoration(labelText: 'Modelo'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Sem modelo'),
                        ),
                        for (final template in templates)
                          DropdownMenuItem(
                            value: template.id,
                            child: Text(
                              template.clauseCount > 0
                                  ? '${template.name} '
                                        '(${template.clauseCount} '
                                        '${template.clauseCount == 1 ? 'cláusula' : 'cláusulas'})'
                                  : template.name,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => templateId = value),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('approved_quote_pick_confirm'),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Gerar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _generating = true;
    });

    try {
      final result = await ref
          .read(contractProvider.notifier)
          .generateForQuote(quoteId: quote.id, templateId: templateId);
      if (!context.mounted) {
        return;
      }

      if (result.isSuccess) {
        ContractsFeedbackPresenter.showSnackBar(
          ContractsFeedback.contractGenerated,
        );
        Navigator.of(context).pop();
        return;
      }

      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.contractWriteError(result),
      );
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              Row(
                children: [
                  const AppIcon(
                    AppIconGlyph.documents,
                    size: 22,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Gerar contrato',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Selecione um orçamento aprovado sem contrato ativo.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
              const SizedBox(height: 20),
              for (final quote in widget.quotes) ...[
                _ApprovedQuoteTile(
                  quote: quote,
                  busy: _generating,
                  onGenerate: () => _generateContract(quote),
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ApprovedQuoteTile extends StatelessWidget {
  const _ApprovedQuoteTile({
    required this.quote,
    required this.busy,
    required this.onGenerate,
  });

  final Quote quote;
  final bool busy;
  final VoidCallback onGenerate;

  String _formatDate(DateTime? value) {
    if (value == null) return '—';
    return QuoteDateFormatter.format(value);
  }

  @override
  Widget build(BuildContext context) {
    final clientName = quote.clientSnapshot.displayName;
    final eventName = quote.eventSnapshot.name?.trim() ?? '';
    final eventLabel = eventName.isEmpty ? '—' : eventName;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quote.number,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  clientName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.mutedWhite,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  'Evento: $eventLabel · '
                  'Validade: ${_formatDate(quote.validUntil)}',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            key: Key('approved_quote_generate_${quote.id}'),
            onPressed: busy ? null : onGenerate,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(
                    AppIconGlyph.add,
                    color: AppColors.primary,
                    size: 18,
                  ),
            label: const Text('Gerar contrato'),
          ),
        ],
      ),
    );
  }
}
