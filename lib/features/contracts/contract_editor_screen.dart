import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../quotes/models/quote.dart';
import '../quotes/providers/quotes_provider.dart';
import 'contracts_feedback.dart';
import 'models/contract.dart';
import 'models/contract_clause.dart';
import 'models/contract_clause_library_item.dart';
import 'models/contract_clause_operation_result.dart';
import 'models/contract_status.dart';
import 'providers/contract_clause_providers.dart';
import 'providers/contract_provider.dart';
import 'utils/contract_quote_presenter.dart';
import 'widgets/contract_clause_form_dialog.dart';
import 'widgets/contract_editor_page_header.dart';

/// Editor completo do contrato (antes da assinatura).
///
/// - Dados comerciais (cliente, evento, data, horário, local, valor, forma
///   de pagamento) vêm do orçamento vinculado e são exibidos como contexto
///   **somente leitura**, com atalho para o orçamento de origem.
/// - Campo editável do próprio contrato: Observações ([Contract.notes]).
/// - Cláusulas: editar, adicionar (específica ou cópia da biblioteca),
///   remover e reordenar.
///
/// Regras da máquina de estados:
/// - RASCUNHO / GERADO: editável.
/// - ENVIADO (aguardando assinatura): NÃO editável — conteúdo já enviado.
/// - ASSINADO: totalmente congelado (somente aditivo/revisão futuros).
class ContractEditorScreen extends ConsumerStatefulWidget {
  const ContractEditorScreen({super.key, required this.contractId});

  final String contractId;

  @override
  ConsumerState<ContractEditorScreen> createState() =>
      _ContractEditorScreenState();
}

class _ContractEditorScreenState extends ConsumerState<ContractEditorScreen> {
  final TextEditingController _notesController = TextEditingController();
  bool _notesHydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contract = ref.watch(contractProvider).value
        ?.where((item) => item.id == widget.contractId)
        .firstOrNull;

    if (contract == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar contrato')),
        body: const Center(child: Text('Contrato não encontrado')),
      );
    }

    if (!_notesHydrated) {
      _notesHydrated = true;
      _notesController.text = contract.notes;
    }

    final editable =
        contract.status == ContractStatus.draft ||
        contract.status == ContractStatus.generated;
    final frozen = contract.status == ContractStatus.signed;

    final clausesAsync = ref.watch(contractClauseProvider(widget.contractId));
    final clauses = clausesAsync.value ?? const <ContractClause>[];

    // Resumo derivado: usa o resumo curto da biblioteca quando a cláusula
    // veio de lá; senão deriva do conteúdo (texto fica gravado no contrato).
    final libraryItems =
        ref.watch(contractClauseLibraryProvider).value ??
        const <ContractClauseLibraryItem>[];
    final librarySummaryById = {
      for (final item in libraryItems) item.id: item.displaySummary,
    };

    final quote = ref.read(quotesProvider.notifier).findById(contract.quoteId);

    return Scaffold(
      appBar: ContractEditorPageHeader(
        number: contract.contractNumber,
        onBack: () => Navigator.maybePop(context),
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
                          'Editar contrato',
                          style: AppTextStyles.displayLarge.copyWith(
                            fontSize: 26,
                          ),
                        ),
                      ),
                      _StatusHint(status: contract.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    contract.contractNumber,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (frozen) ...[
                    const _FrozenNotice(),
                    const SizedBox(height: 16),
                  ],
                  if (!editable && !frozen) ...[
                    const _ReadOnlyNotice(),
                    const SizedBox(height: 16),
                  ],
                  _ContractDataSection(
                    quote: quote,
                    editable: editable,
                    notesController: _notesController,
                  ),
                  const SizedBox(height: 20),
                  const _EditorSectionTitle(
                    title: 'CLÁUSULAS DO CONTRATO',
                    subtitle:
                        'Número, título, conteúdo e origem de cada cláusula.',
                  ),
                  const SizedBox(height: 16),
                  if (clausesAsync.isLoading) ...[
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else if (clauses.isEmpty) ...[
                    const _ClauseListEmptyState(),
                  ] else ...[
                    for (var i = 0; i < clauses.length; i++) ...[
                      _ClauseCard(
                        clause: clauses[i],
                        summary: librarySummaryById[clauses[i].sourceLibraryId],
                        canEdit: editable,
                        onEdit: editable
                            ? () => _editClause(clauses[i])
                            : null,
                        onRemove: editable
                            ? () => _removeClause(clauses[i])
                            : null,
                        onMoveUp: editable && i > 0
                            ? () => _moveClause(
                                clauses[i].id,
                                clauses[i].position - 1,
                              )
                            : null,
                        onMoveDown: editable && i < clauses.length - 1
                            ? () => _moveClause(
                                clauses[i].id,
                                clauses[i].position + 1,
                              )
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                  if (editable) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            key: const Key('contract_editor_add_specific'),
                            label: 'Adicionar cláusula',
                            iconWidget: const AppIcon(
                              AppIconGlyph.add,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onPressed: () => _addSpecific(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SecondaryButton(
                            key: const Key('contract_editor_add_library'),
                            label: 'Adicionar da biblioteca',
                            iconWidget: const AppIcon(
                              AppIconGlyph.library,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onPressed: () => _addFromLibrary(),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (editable) ...[
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(
                            key: const Key('contract_editor_save'),
                            label: 'Salvar alterações',
                            isLoading: _saving,
                            onPressed: _saving
                                ? null
                                : () => _saveChanges(contract),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: SecondaryButton(
                            key: const Key('contract_editor_preview_pdf'),
                            label: 'Pré-visualizar PDF',
                            iconWidget: const AppIcon(
                              AppIconGlyph.pdf,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onPressed: _saving
                                ? null
                                : () => _saveAndPreview(contract),
                          ),
                        ),
                      ],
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

  Future<void> _saveChanges(Contract contract) async {
    setState(() => _saving = true);
    final result = await ref
        .read(contractProvider.notifier)
        .updateNotes(contract.id, _notesController.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(ContractsFeedback.contractUpdated);
      if (context.mounted) context.pop();
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.contractWriteError(result),
      );
    }
  }

  /// PRÉ-VISUALIZAÇÃO = MESMO DOCUMENTO REAL (regra obrigatória).
  ///
  /// As alterações DEVEM estar salvas antes da pré-visualização: primeiro
  /// persiste as observações, depois abre a tela de pré-visualização que gera
  /// o mesmo PDF real a partir do contrato persistido.
  Future<void> _saveAndPreview(Contract contract) async {
    setState(() => _saving = true);
    final result = await ref
        .read(contractProvider.notifier)
        .updateNotes(contract.id, _notesController.text);
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(
        ContractsFeedback.contractUpdated,
      );
      if (context.mounted) {
        context.push(AppRoutes.contractPdf(contract.id));
      }
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.contractWriteError(result),
      );
    }
  }

  Future<void> _addSpecific() async {
    final result = await showContractClauseFormDialog(
      context: context,
      titleLabel: 'Nova cláusula',
      submitLabel: 'Adicionar',
    );
    if (result == null || !mounted) return;

    final outcome = await ref
        .read(contractClauseProvider(widget.contractId).notifier)
        .addSpecificClause(title: result.title, content: result.content);
    _handleResult(outcome);
  }

  Future<void> _addFromLibrary() async {
    final library = await ref.read(contractClauseLibraryProvider.future);
    final active = library.where((item) => item.active).toList(growable: false);

    if (!mounted) return;
    if (active.isEmpty) {
      ContractsFeedbackPresenter.showError(
        'A biblioteca não possui cláusulas ativas.',
      );
      return;
    }

    final selected = await showModalBottomSheet<ContractClauseLibraryItem>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) {
        return _LibraryPickerSheet(items: active);
      },
    );
    if (selected == null || !mounted) return;

    final outcome = await ref
        .read(contractClauseProvider(widget.contractId).notifier)
        .addFromLibrary(libraryItemId: selected.id);
    _handleResult(outcome);
  }

  Future<void> _editClause(ContractClause clause) async {
    final result = await showContractClauseFormDialog(
      context: context,
      initialTitle: clause.title,
      initialContent: clause.content,
      titleLabel: 'Editar cláusula',
      submitLabel: 'Salvar',
    );
    if (result == null || !mounted) return;

    final outcome = await ref
        .read(contractClauseProvider(widget.contractId).notifier)
        .updateClause(
          clauseId: clause.id,
          title: result.title,
          content: result.content,
        );
    _handleResult(outcome);
  }

  Future<void> _removeClause(ContractClause clause) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remover cláusula'),
          content: Text(
            'Remover "${clause.title}" do contrato?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Voltar'),
            ),
            TextButton(
              key: const Key('contract_clause_remove_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Remover'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final outcome = await ref
        .read(contractClauseProvider(widget.contractId).notifier)
        .removeClause(clause.id);
    _handleResult(outcome);
  }

  Future<void> _moveClause(String clauseId, int targetPosition) async {
    final outcome = await ref
        .read(contractClauseProvider(widget.contractId).notifier)
        .moveClause(clauseId: clauseId, targetPosition: targetPosition);
    _handleResult(outcome);
  }

  void _handleResult(ContractClauseOperationResult result) {
    switch (result.status) {
      case ContractClauseOperationStatus.success:
        ContractsFeedbackPresenter.showSnackBar(
          ContractsFeedback.clauseSaved,
        );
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
}

class _StatusHint extends StatelessWidget {
  const _StatusHint({required this.status});

  final ContractStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      ContractStatus.draft => ('RASCUNHO — editável', AppColors.primary),
      ContractStatus.generated => ('GERADO — editável', AppColors.primary),
      ContractStatus.sent => ('ENVIADO — somente leitura', AppColors.mutedWhite),
      ContractStatus.signed => ('ASSINADO — congelado', AppColors.success),
      ContractStatus.cancelled => ('CANCELADO', AppColors.error),
      ContractStatus.expired => ('EXPIRADO', AppColors.secondaryText),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _EditorSectionTitle extends StatelessWidget {
  const _EditorSectionTitle({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 3,
              height: 18,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              title,
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ],
    );
  }
}

class _FrozenNotice extends StatelessWidget {
  const _FrozenNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('contract_editor_frozen_notice'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIcon(
                AppIconGlyph.lock,
                size: 20,
                color: AppColors.success,
              ),
              const SizedBox(width: 10),
              Text(
                'DOCUMENTO CONGELADO',
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Alterações futuras somente por aditivo ou revisão.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.success,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyNotice extends StatelessWidget {
  const _ReadOnlyNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.secondaryText.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.secondaryText.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const AppIcon(
            AppIconGlyph.info,
            size: 18,
            color: AppColors.mutedWhite,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Este contrato já foi enviado ao cliente. '
              'O conteúdo não pode ser alterado diretamente; '
              'mudanças futuras ocorrerão por aditivo/revisão.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.mutedWhite,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContractDataSection extends StatelessWidget {
  const _ContractDataSection({
    required this.quote,
    required this.editable,
    required this.notesController,
  });

  final Quote? quote;
  final bool editable;
  final TextEditingController notesController;

  String get _eventTime {
    final start = quote?.eventSnapshot.startTime?.trim();
    final end = quote?.eventSnapshot.endTime?.trim();
    if ((start == null || start.isEmpty) && (end == null || end.isEmpty)) {
      return '';
    }
    if (start == null || start.isEmpty) return end!;
    if (end == null || end.isEmpty) return start;
    return '$start – $end';
  }

  @override
  Widget build(BuildContext context) {
    final time = _eventTime;
    final paymentTerms = quote?.paymentTerms?.trim();
    final origin = quote;

    return AppCard(
      key: const Key('contract_editor_data_section'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _EditorSectionTitle(
            title: 'DADOS DO CONTRATO',
            subtitle:
                'Dados comerciais do orçamento de origem — contexto somente '
                'leitura.',
          ),
          const SizedBox(height: 16),
          _DataInfoRow(
            label: 'CLIENTE',
            value: ContractQuotePresenter.clientName(quote),
          ),
          _DataInfoRow(
            label: 'EVENTO',
            value: ContractQuotePresenter.eventName(quote),
          ),
          _DataInfoRow(
            label: 'DATA DO EVENTO',
            value: ContractQuotePresenter.eventDate(quote),
          ),
          if (time.isNotEmpty) _DataInfoRow(label: 'HORÁRIO', value: time),
          _DataInfoRow(
            label: 'LOCAL',
            value: ContractQuotePresenter.eventLocal(quote),
          ),
          _DataInfoRow(
            label: 'ORÇAMENTO',
            value: origin?.number ?? '—',
            isLink: origin != null,
            onTap: origin == null
                ? null
                : () => context.push(AppRoutes.quotesDetail(origin.id)),
          ),
          _DataInfoRow(
            label: 'VALOR',
            value: ContractQuotePresenter.value(quote),
            highlighted: true,
          ),
          if (paymentTerms != null && paymentTerms.isNotEmpty)
            _DataInfoRow(label: 'FORMA DE PAGAMENTO', value: paymentTerms),
          const Divider(height: 24, color: AppColors.border),
          Text('Observações', style: AppTextStyles.titleMedium),
          const SizedBox(height: 8),
          AppTextField(
            key: const Key('contract_editor_notes'),
            label: 'Observações do contrato',
            hint: 'Registre observações que constarão no contrato.',
            controller: notesController,
            enabled: editable,
            maxLines: 3,
          ),
        ],
      ),
    );
  }
}

class _DataInfoRow extends StatelessWidget {
  const _DataInfoRow({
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
    final valueColor = highlighted || isLink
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

class _ClauseCard extends StatelessWidget {
  const _ClauseCard({
    required this.clause,
    required this.canEdit,
    this.summary,
    this.onEdit,
    this.onRemove,
    this.onMoveUp,
    this.onMoveDown,
  });

  final ContractClause clause;
  final bool canEdit;

  /// Resumo curto (da biblioteca quando a cláusula veio de lá; senão derivado
  /// do conteúdo).
  final String? summary;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  /// Resumo curto exibido no card. Quando a cláusula veio da biblioteca com
  /// um resumo real, usa-o; caso contrário deriva do conteúdo apenas quando o
  /// conteúdo não é exibido integralmente abaixo (evita duplicação visual).
  String? get _displaySummary {
    final value = summary?.trim();
    if (value != null && value.isNotEmpty && value != clause.content.trim()) {
      if (value.length <= 140) return value;
      return '${value.substring(0, 137)}…';
    }
    final fallback = clause.content.trim();
    if (fallback.length <= 140) return null;
    return '${fallback.substring(0, 137)}…';
  }

  @override
  Widget build(BuildContext context) {
    final displaySummary = _displaySummary;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${clause.position}',
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            clause.title,
                            style: AppTextStyles.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _OriginBadge(
                          fromLibrary: clause.isFromLibrary,
                          edited: clause.editedFromLibrary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (displaySummary != null) ...[
                      Text(
                        displaySummary,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.mutedWhite,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      clause.content,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (canEdit) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  key: Key('contract_clause_move_up_${clause.id}'),
                  tooltip: 'Subir',
                  onPressed: onMoveUp,
                  icon: const AppIcon(
                    AppIconGlyph.arrowUp,
                    size: 18,
                    color: AppColors.mutedWhite,
                  ),
                ),
                IconButton(
                  key: Key('contract_clause_move_down_${clause.id}'),
                  tooltip: 'Descer',
                  onPressed: onMoveDown,
                  icon: const AppIcon(
                    AppIconGlyph.arrowDown,
                    size: 18,
                    color: AppColors.mutedWhite,
                  ),
                ),
                IconButton(
                  key: Key('contract_clause_edit_${clause.id}'),
                  tooltip: 'Editar cláusula',
                  onPressed: onEdit,
                  icon: const AppIcon(
                    AppIconGlyph.edit,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                IconButton(
                  key: Key('contract_clause_remove_${clause.id}'),
                  tooltip: 'Remover cláusula',
                  onPressed: onRemove,
                  icon: const AppIcon(
                    AppIconGlyph.trash,
                    size: 18,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OriginBadge extends StatelessWidget {
  const _OriginBadge({required this.fromLibrary, this.edited = false});

  final bool fromLibrary;
  final bool edited;

  @override
  Widget build(BuildContext context) {
    final label = fromLibrary
        ? (edited ? 'BIBLIOTECA • EDITADA' : 'BIBLIOTECA')
        : 'ESPECÍFICA';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: AppColors.primary,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _ClauseListEmptyState extends StatelessWidget {
  const _ClauseListEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        children: [
          const AppIcon(
            AppIconGlyph.contracts,
            size: 32,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 10),
          Text(
            'Este contrato ainda não possui cláusulas',
            style: AppTextStyles.titleSmall.copyWith(
              color: AppColors.mutedWhite,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Adicione cláusulas específicas deste contrato ou aplique '
              'cláusulas da biblioteca. No detalhe do contrato você também '
              'pode adicionar as cláusulas recomendadas para este tipo de '
              'evento de uma só vez.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LibraryPickerSheet extends StatelessWidget {
  const _LibraryPickerSheet({required this.items});

  final List<ContractClauseLibraryItem> items;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                'Adicionar da biblioteca',
                style: AppTextStyles.titleMedium,
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: AppColors.border),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    key: Key('contract_library_pick_${item.id}'),
                    title: Text(
                      item.title,
                      style: AppTextStyles.bodyLarge.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      item.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => Navigator.of(context).pop(item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
