import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_empty_state.dart';
import '../quotes/providers/quotes_provider.dart';
import '../quotes/utils/quote_date_formatter.dart';
import '../quotes/widgets/quote_status_badge.dart';
import 'contracts_feedback.dart';
import 'models/contract.dart';
import 'models/contract_status.dart';
import 'providers/contract_template_provider.dart';
import 'providers/quote_contract_provider.dart';
import 'widgets/contract_status_badge.dart';

class QuoteContractsScreen extends ConsumerWidget {
  const QuoteContractsScreen({super.key, required this.quoteId});

  final String quoteId;

  String _formatDate(DateTime? value) {
    if (value == null) return '—';
    return QuoteDateFormatter.format(value);
  }

  Future<void> _generate(BuildContext context, WidgetRef ref) async {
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
              content: templates.isEmpty
                  ? const Text(
                      'Nenhum modelo ativo. O contrato será gerado sem modelo.',
                    )
                  : DropdownButtonFormField<String?>(
                      key: const Key('quote_contract_form_template'),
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
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancelar'),
                ),
                TextButton(
                  key: const Key('quote_contract_form_save'),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Gerar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final result = await ref
        .read(quoteContractProvider(quoteId).notifier)
        .generate(templateId: templateId);
    if (!context.mounted) return;
    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(
        ContractsFeedback.contractGenerated,
      );
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.contractWriteError(result),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(quoteContractProvider(quoteId));
    final summaryAsync = ref.watch(quoteContractSummaryProvider(quoteId));
    final quote = ref.read(quotesProvider.notifier).findById(quoteId);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 108,
        automaticallyImplyLeading: false,
        centerTitle: false,
        titleSpacing: 24,
        leadingWidth: 152,
        leading: Tooltip(
          message: 'Voltar',
          child: TextButton.icon(
            key: const Key('quote_contracts_back_button'),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.quotes);
              }
            },
            icon: const Icon(Icons.arrow_back, size: 20),
            label: const Text('Orçamento'),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.secondaryText,
              textStyle: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'JURÍDICO',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Contratos do orçamento',
              style: AppTextStyles.headlineMedium.copyWith(fontSize: 24),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        actions: [
          AppHeaderAction(
            key: const Key('quote_contract_generate'),
            glyph: AppIconGlyph.add,
            tooltip: 'Gerar contrato',
            onPressed: () => _generate(context, ref),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                InkWell(
                  key: const Key('quote_contracts_brand_logo'),
                  onTap: () => context.go(AppRoutes.dashboard),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Text(
                      'OPPER PRO',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: itemsAsync.when(
        data: (items) {
          final summary = summaryAsync.value;
          final latest = summary?.latestContract;
          return ListView(
            key: const Key('quote_contract_list'),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppCard(
                        key: const Key('quote_contract_summary_status'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    quote?.number ?? 'Orçamento',
                                    style: AppTextStyles.titleMedium.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Contratos vinculados',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Status do orçamento: ',
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.secondaryText,
                                        ),
                                      ),
                                      if (quote != null)
                                        QuoteStatusBadge(status: quote.status)
                                      else
                                        const Text(
                                          '—',
                                          style: TextStyle(
                                            color: AppColors.secondaryText,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _lastContractHint(latest),
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: AppEmptyState(
                            iconWidget: const AppIcon(
                              AppIconGlyph.documents,
                              size: 48,
                              color: AppColors.primary,
                            ),
                            title: 'Nenhum contrato vinculado ainda',
                            message:
                                'Nenhum contrato associado a este orçamento.',
                            primaryActionLabel: 'GERAR PRIMEIRO CONTRATO',
                            primaryActionKey: const Key(
                              'quote_contracts_empty_generate_button',
                            ),
                            onPrimaryAction: () => _generate(context, ref),
                          ),
                        )
                      else
                        for (final item in items) ...[
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              key: Key('quote_contract_card_${item.id}'),
                              onTap: () => context.push(
                                AppRoutes.contractDetail(item.id),
                              ),
                              borderRadius: BorderRadius.circular(20),
                              child: AppCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: _statusColor(item.status),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.contractNumber,
                                                  style: AppTextStyles
                                                      .titleMedium
                                                      .copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              ContractStatusBadge(
                                                status: item.status,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Status: ${item.status.label}',
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  color:
                                                      AppColors.secondaryText,
                                                  fontSize: 13,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Gerado: ${_formatDate(item.generatedAt)} · '
                                            'Enviado: ${_formatDate(item.sentAt)} · '
                                            'Assinado: ${_formatDate(item.signedAt)}',
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                  color:
                                                      AppColors.secondaryText,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const AppIcon(
                                      AppIconGlyph.chevronRight,
                                      size: 22,
                                      color: AppColors.secondaryText,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
      ),
    );
  }

  Color _statusColor(ContractStatus status) {
    return switch (status) {
      ContractStatus.draft => AppColors.secondaryText,
      ContractStatus.generated => AppColors.primary,
      ContractStatus.sent => AppColors.warning,
      ContractStatus.signed => AppColors.success,
      ContractStatus.cancelled => AppColors.error,
      ContractStatus.expired => AppColors.secondaryText,
    };
  }

  /// Hint sobre o último contrato vinculado, sem confundir com o status do
  /// orçamento (que agora é exibido pelo [QuoteStatusBadge] no cabeçalho).
  String _lastContractHint(Contract? latest) {
    if (latest == null) return 'Nenhum contrato vinculado ainda.';
    if (latest.status.isActive) {
      return 'Contrato ativo: ${latest.contractNumber} '
          '(${latest.status.label}).';
    }
    return 'Último contrato: ${latest.contractNumber} '
        '(${latest.status.label} — histórico).';
  }
}
