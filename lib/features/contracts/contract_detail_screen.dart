import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../quotes/providers/quotes_provider.dart';
import '../quotes/utils/quote_date_formatter.dart';
import 'contracts_feedback.dart';
import 'models/contract_clause_operation_result.dart';
import 'models/contract_status.dart';
import 'providers/contract_clause_providers.dart';
import 'providers/contract_pdf_providers.dart';
import 'providers/contract_provider.dart';
import 'providers/contract_recommended_clauses_provider.dart';
import 'providers/contract_workflow_provider.dart';
import 'providers/quote_contract_provider.dart';
import 'utils/contract_quote_presenter.dart';
import 'widgets/contract_clauses_section.dart';
import 'widgets/contract_detail_page_header.dart';
import 'widgets/contract_pdf_actions_menu.dart';
import 'widgets/contract_status_badge.dart';

class ContractDetailScreen extends ConsumerStatefulWidget {
  const ContractDetailScreen({super.key, required this.contractId});

  final String contractId;

  @override
  ConsumerState<ContractDetailScreen> createState() =>
      _ContractDetailScreenState();
}

class _ContractDetailScreenState extends ConsumerState<ContractDetailScreen> {
  bool _generatingPdf = false;

  String _formatDate(DateTime? value) {
    if (value == null) return 'Não informado';
    return QuoteDateFormatter.format(value);
  }

  Future<void> _generatePdf(String contractId, String contractNumber) async {
    if (_generatingPdf) return;
    setState(() => _generatingPdf = true);
    try {
      final contract = ref
          .read(contractProvider)
          .value
          ?.where((item) => item.id == contractId)
          .firstOrNull;
      if (contract == null) {
        ContractsFeedbackPresenter.showError('Contrato não encontrado.');
        return;
      }

      final generation = await ref
          .read(contractPdfGeneratorServiceProvider)
          .generate(contract);
      if (!generation.isSuccess || generation.bytes == null) {
        ContractsFeedbackPresenter.showError(
          generation.errorMessage ?? 'Não foi possível gerar o PDF.',
        );
        return;
      }

      final filename =
          'contrato_${contractNumber.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '_')}.pdf';
      final exported = await ref
          .read(contractPdfExportServiceProvider)
          .export(bytes: generation.bytes!, filename: filename);
      if (exported.isSuccess) {
        final savedPath = exported.savedPath;
        if (savedPath != null) {
          // Persiste o caminho real do arquivo no contrato (filePath) e abre o
          // documento no visualizador padrão.
          await ref
              .read(contractProvider.notifier)
              .saveFilePath(contract.id, savedPath);
          await ref.read(contractPdfOpenerServiceProvider).open(savedPath);
        }
        ContractsFeedbackPresenter.showSnackBar(
          ContractsFeedback.contractPdfExported,
        );
      }
      // Cancelled: silent. Failed: message only when not cancelled.
      if (!exported.isSuccess && !exported.isCancelled) {
        ContractsFeedbackPresenter.showError(
          'Não foi possível exportar o PDF do contrato.',
        );
      }
    } finally {
      if (mounted) setState(() => _generatingPdf = false);
    }
  }

  /// ADICIONAR CLÁUSULAS RECOMENDADAS — para contratos sem cláusulas.
  ///
  /// Resolve as cláusulas aplicáveis (modelo → categoria → biblioteca), mostra
  /// confirmação e persiste cópias independentes no contrato, atualizando o
  /// detalhe imediatamente.
  Future<void> _addRecommendedClauses() async {
    final contract = ref
        .read(contractProvider)
        .value
        ?.where((item) => item.id == widget.contractId)
        .firstOrNull;
    if (contract == null) {
      ContractsFeedbackPresenter.showError('Contrato não encontrado.');
      return;
    }
    final quote = ref.read(quotesProvider.notifier).findById(contract.quoteId);
    if (quote == null) {
      ContractsFeedbackPresenter.showError(
        'Orçamento vinculado não encontrado.',
      );
      return;
    }

    final sources = await ref
        .read(contractRecommendedClausesResolverProvider)
        .resolve(contract: contract, quote: quote);
    if (!mounted) return;

    if (sources.isEmpty) {
      ContractsFeedbackPresenter.showError(
        'Não há cláusulas recomendadas disponíveis para este contrato. '
        'Cadastre cláusulas na biblioteca ou defina um modelo.',
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Adicionar cláusulas recomendadas'),
          content: Text(
            '${sources.length} cláusula${sources.length == 1 ? '' : 's'} '
            'serão copiadas para este contrato como cópias independentes '
            '(o texto fica gravado no contrato; alterações futuras na '
            'biblioteca ou no modelo não o alteram).\n\n'
            '${sources.take(4).map((s) => '• ${s.title}').join('\n')}'
            '${sources.length > 4 ? '\n• … mais ${sources.length - 4}' : ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Voltar'),
            ),
            FilledButton(
              key: const Key('contract_add_recommended_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: const Text('Adicionar'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final outcome = await ref
        .read(contractClauseProvider(contract.id).notifier)
        .addRecommendedClauses(sources);
    _handleClauseResult(outcome);
  }

  void _handleClauseResult(ContractClauseOperationResult result) {
    if (!mounted) return;
    switch (result.status) {
      case ContractClauseOperationStatus.success:
        ContractsFeedbackPresenter.showSnackBar(ContractsFeedback.clauseSaved);
      case ContractClauseOperationStatus.contractFrozen:
        ContractsFeedbackPresenter.showError(
          'Contrato assinado é um documento congelado. '
          'Alterações somente por aditivo/revisão.',
        );
      case ContractClauseOperationStatus.contractNotEditable:
        ContractsFeedbackPresenter.showError(
          'Este contrato já foi enviado e não pode ser editado diretamente.',
        );
      case ContractClauseOperationStatus.validationFailed:
        ContractsFeedbackPresenter.showError(
          result.errors.isEmpty
              ? 'Verifique os dados da cláusula.'
              : result.errors.first,
        );
      case ContractClauseOperationStatus.libraryItemInactive:
        ContractsFeedbackPresenter.showError(
          'Esta cláusula da biblioteca está inativa.',
        );
      case ContractClauseOperationStatus.libraryItemNotFound:
        ContractsFeedbackPresenter.showError(
          'Cláusula da biblioteca não encontrada.',
        );
      case ContractClauseOperationStatus.contractNotFound:
      case ContractClauseOperationStatus.notFound:
        ContractsFeedbackPresenter.showError('Contrato não encontrado.');
      case ContractClauseOperationStatus.failure:
        ContractsFeedbackPresenter.showError(
          'Não foi possível concluir a operação. Tente novamente.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final contract = ref
        .watch(contractProvider)
        .value
        ?.where((item) => item.id == widget.contractId)
        .firstOrNull;

    if (contract == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Contrato')),
        body: const Center(child: Text('Contrato não encontrado')),
      );
    }

    final workflow = ref
        .watch(contractWorkflowSummaryProvider(widget.contractId))
        .value;
    final canCancel = workflow?.canCancel ?? false;
    final canMarkSent = workflow?.canMarkSent ?? false;
    final canSign = workflow?.canSign ?? false;
    final editable =
        contract.status == ContractStatus.draft ||
        contract.status == ContractStatus.generated;
    // Ações de EDIÇÃO/REGENERAÇÃO existem somente em RASCUNHO/GERADO.
    // ENVIADO/ASSINADO/CANCELADO/EXPIRADO: documento congelado — as ações de
    // consulta (Visualizar/Baixar/Reenviar) continuam disponíveis e são somente
    // leitura, geradas a partir da fotografia congelada do contrato.
    // Exclusão permitida somente para contratos descartáveis (draft /
    // generated / cancelled), conforme política de negócio. sent/signed/expired
    // não mostram a ação.
    final canDelete =
        contract.status == ContractStatus.draft ||
        contract.status == ContractStatus.generated ||
        contract.status == ContractStatus.cancelled;

    final quote = ref.read(quotesProvider.notifier).findById(contract.quoteId);

    return Scaffold(
      appBar: ContractDetailPageHeader(
        number: contract.contractNumber,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.contracts);
          }
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          contract.contractNumber,
                          style: AppTextStyles.displayLarge.copyWith(
                            fontSize: 28,
                          ),
                        ),
                      ),
                      ContractStatusBadge(
                        status: contract.status,
                        prominent: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gerado do ${quote?.number ?? 'orçamento vinculado'}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  if (contract.isSigned) ...[
                    const SizedBox(height: 16),
                    const _FrozenBanner(),
                  ],
                  const SizedBox(height: 20),
                  AppCard(
                    key: const Key('contract_detail_card'),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _DetailRow(
                          label: 'CLIENTE',
                          value: ContractQuotePresenter.clientName(quote),
                        ),
                        _DetailRow(
                          label: 'EVENTO',
                          value: ContractQuotePresenter.eventName(quote),
                        ),
                        _DetailRow(
                          label: 'DATA DO EVENTO',
                          value: ContractQuotePresenter.eventDate(quote),
                        ),
                        _DetailRow(
                          label: 'LOCAL',
                          value: ContractQuotePresenter.eventLocal(quote),
                        ),
                        _DetailRow(
                          label: 'ORÇAMENTO',
                          value: quote?.number ?? '—',
                          isLink: quote != null,
                          onTap: quote == null
                              ? null
                              : () => context.push(
                                  AppRoutes.quotesDetail(contract.quoteId),
                                ),
                        ),
                        _DetailRow(
                          label: 'VALOR',
                          value: ContractQuotePresenter.value(quote),
                          highlighted: true,
                        ),
                        _DetailRow(
                          label: 'STATUS',
                          value: _statusLabel(contract.status),
                        ),
                        const Divider(height: 24, color: AppColors.border),
                        Text('Cronograma', style: AppTextStyles.titleMedium),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: 'Gerado',
                          value: _formatDate(contract.generatedAt),
                        ),
                        _DetailRow(
                          label: 'Enviado',
                          value: _formatDate(contract.sentAt),
                        ),
                        _DetailRow(
                          label: 'Assinado',
                          value: _formatDate(contract.signedAt),
                        ),
                        _DetailRow(
                          label: 'Expira',
                          value: _formatDate(contract.expiresAt),
                        ),
                        if (contract.notes.isNotEmpty) ...[
                          const Divider(height: 24, color: AppColors.border),
                          Text('Observações', style: AppTextStyles.titleMedium),
                          const SizedBox(height: 8),
                          Text(
                            contract.notes,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.mutedWhite,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ContractClausesSection(
                    contractId: contract.id,
                    contractStatus: contract.status,
                    onAddRecommendedClauses: editable
                        ? _addRecommendedClauses
                        : null,
                  ),
                  const SizedBox(height: 20),
                  // Ações conforme o estado do contrato.
                  //
                  // Largura: numa tela de iPhone três botões lado a lado dão
                  // ~110 px cada, e "Pré-visualizar PDF" quebrava palavra por
                  // palavra. A linha só é mantida em tela larga; no celular as
                  // três ações ficam empilhadas, cada uma com a largura toda,
                  // o que preserva os três rótulos inteiros. A ordem e as
                  // funções não mudam, e "Gerar PDF" continua preenchido.
                  if (editable)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final edit = SecondaryButton(
                          key: const Key('contract_detail_edit'),
                          label: 'Editar contrato',
                          iconWidget: const AppIcon(
                            AppIconGlyph.edit,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          onPressed: () => context.push(
                            AppRoutes.contractEditor(contract.id),
                          ),
                        );
                        final preview = SecondaryButton(
                          key: const Key('contract_detail_preview_pdf'),
                          label: 'Pré-visualizar PDF',
                          iconWidget: const AppIcon(
                            AppIconGlyph.pdf,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          onPressed: () => context.push(
                            AppRoutes.contractPdf(contract.id),
                          ),
                        );
                        final generate = PrimaryButton(
                          key: const Key('contract_detail_generate_pdf'),
                          label: _generatingPdf
                              ? 'Gerando PDF…'
                              : 'Gerar PDF',
                          isLoading: _generatingPdf,
                          onPressed: _generatingPdf
                              ? null
                              : () => _generatePdf(
                                  contract.id,
                                  contract.contractNumber,
                                ),
                        );
                        // 520 px é o mínimo em que os três rótulos cabem lado
                        // a lado sem ceder largura (soma dos textos + ícones +
                        // folga interna de cada botão).
                        if (constraints.maxWidth >= 520) {
                          return Row(
                            children: [
                              Expanded(child: edit),
                              const SizedBox(width: 12),
                              Expanded(child: preview),
                              const SizedBox(width: 12),
                              Expanded(child: generate),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            edit,
                            const SizedBox(height: 10),
                            preview,
                            const SizedBox(height: 10),
                            generate,
                          ],
                        );
                      },
                    ),
                  // VISUALIZAR / BAIXAR / REENVIAR — disponíveis em QUALQUER
                  // status. O PDF é sempre gerado a partir da fotografia
                  // congelada do contrato (`ContractEventSnapshot`) e aberto em
                  // memória: nenhum arquivo externo é necessário e nenhum dado
                  // é gravado no banco.
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          key: const Key('contract_detail_view_pdf'),
                          label: 'Visualizar PDF',
                          iconWidget: const AppIcon(
                            AppIconGlyph.pdf,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          onPressed: () => context.push(
                            AppRoutes.contractPdf(contract.id),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ContractPdfActionsMenu(
                        contract: contract,
                        onViewPdf: () => context.push(
                          AppRoutes.contractPdf(contract.id),
                        ),
                      ),
                    ],
                  ),
                  if (canMarkSent) ...[
                    const SizedBox(height: 12),
                    PrimaryButton(
                      key: const Key('contract_detail_mark_sent'),
                      label: 'Marcar como enviado',
                      onPressed: () async {
                        final result = await ref
                            .read(contractProvider.notifier)
                            .markSent(contract.id);
                        if (result.isSuccess) {
                          ContractsFeedbackPresenter.showSnackBar(
                            ContractsFeedback.contractSent,
                          );
                        } else {
                          ContractsFeedbackPresenter.showError(
                            ContractsFeedbackPresenter.contractWriteError(
                              result,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                  if (canSign) ...[
                    const SizedBox(height: 12),
                    PrimaryButton(
                      key: const Key('contract_detail_mark_signed'),
                      label: 'Marcar como assinado',
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              title: const Text('Marcar como assinado'),
                              content: Text(
                                'Confirmar que "${contract.contractNumber}" '
                                'foi assinado?\n\n'
                                'O contrato será considerado assinado e o '
                                'documento será congelado: alterações '
                                'posteriores de cláusulas não serão '
                                'permitidas.\n\n'
                                'Esta ação é terminal e não pode ser '
                                'desfeita.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: const Text('Voltar'),
                                ),
                                TextButton(
                                  key: const Key(
                                    'contract_mark_signed_confirm',
                                  ),
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  child: const Text('Confirmar assinatura'),
                                ),
                              ],
                            );
                          },
                        );
                        if (confirmed != true) return;
                        final result = await ref
                            .read(contractProvider.notifier)
                            .markSigned(contract.id);
                        if (result.isSuccess) {
                          ContractsFeedbackPresenter.showSnackBar(
                            ContractsFeedback.contractSigned,
                          );
                        } else {
                          ContractsFeedbackPresenter.showError(
                            ContractsFeedbackPresenter.contractWriteError(
                              result,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                  if (canCancel) ...[
                    const SizedBox(height: 12),
                    SecondaryButton(
                      key: const Key('contract_detail_cancel'),
                      label: 'Cancelar contrato',
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              title: const Text('Cancelar contrato'),
                              content: Text(
                                'Cancelar "${contract.contractNumber}"?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: const Text('Voltar'),
                                ),
                                TextButton(
                                  key: const Key('contract_cancel_confirm'),
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                  ),
                                  child: const Text('Cancelar'),
                                ),
                              ],
                            );
                          },
                        );
                        if (confirmed != true) return;
                        final result = await ref
                            .read(contractProvider.notifier)
                            .cancelContract(contract.id);
                        if (result.isSuccess) {
                          ContractsFeedbackPresenter.showSnackBar(
                            ContractsFeedback.contractCancelled,
                          );
                          if (context.mounted) context.pop();
                        } else {
                          ContractsFeedbackPresenter.showError(
                            ContractsFeedbackPresenter.contractWriteError(
                              result,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                  if (canDelete) ...[
                    const SizedBox(height: 12),
                    SecondaryButton(
                      key: const Key('contract_detail_delete'),
                      label: 'Excluir contrato',
                      iconWidget: const AppIcon(
                        AppIconGlyph.trash,
                        size: 18,
                        color: AppColors.error,
                      ),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              backgroundColor: AppColors.surface,
                              title: const Text('Excluir contrato'),
                              content: Text(
                                'Excluir "${contract.contractNumber}"? '
                                'Esta ação não pode ser desfeita e removerá '
                                'o contrato e suas cláusulas.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: const Text('Voltar'),
                                ),
                                TextButton(
                                  key: const Key('contract_delete_confirm'),
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                  ),
                                  child: const Text('Excluir'),
                                ),
                              ],
                            );
                          },
                        );
                        if (confirmed != true) return;
                        final result = await ref
                            .read(contractProvider.notifier)
                            .deleteContract(contract.id);
                        if (result.isDeleted) {
                          // Garante que a lista de contratos do orçamento
                          // (QuoteContractsScreen) reflita a exclusão ao voltar.
                          ref.invalidate(
                            quoteContractProvider(contract.quoteId),
                          );
                          ContractsFeedbackPresenter.showSnackBar(
                            ContractsFeedback.contractDeleted,
                          );
                          if (context.mounted) context.pop();
                        } else {
                          ContractsFeedbackPresenter.showError(
                            ContractsFeedbackPresenter.contractWriteError(
                              result,
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(ContractStatus status) {
    return switch (status) {
      ContractStatus.draft => 'Rascunho',
      ContractStatus.generated => 'Gerado',
      ContractStatus.sent => 'Aguardando assinatura',
      ContractStatus.signed => 'Assinado',
      ContractStatus.cancelled => 'Cancelado',
      ContractStatus.expired => 'Expirado',
    };
  }
}

class _FrozenBanner extends StatelessWidget {
  const _FrozenBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('contract_detail_frozen_banner'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const AppIcon(
              AppIconGlyph.lock,
              size: 20,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DOCUMENTO CONGELADO',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Alterações futuras somente por aditivo ou revisão.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.success,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.highlighted = false,
    this.isLink = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool highlighted;
  final bool isLink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final valueColor = highlighted
        ? AppColors.primary
        : isLink
        ? AppColors.primary
        : AppColors.white;
    final valueText = Text(
      value,
      style: AppTextStyles.bodyLarge.copyWith(
        color: valueColor,
        fontWeight: highlighted || isLink ? FontWeight.w700 : FontWeight.w500,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          Expanded(
            child: isLink && onTap != null
                ? InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(child: valueText),
                        const SizedBox(width: 4),
                        const AppIcon(
                          AppIconGlyph.openInNew,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  )
                : valueText,
          ),
        ],
      ),
    );
  }
}
