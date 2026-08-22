import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/secondary_button.dart';
import 'contracts_feedback.dart';
import 'models/contract_clause_applicability.dart';
import 'models/contract_clause_library_item.dart';
import 'models/contract_clause_library_operation_result.dart';
import 'providers/contract_clause_providers.dart';
import 'widgets/contract_clause_form_dialog.dart';
import 'widgets/contract_clause_library_page_header.dart';

/// Biblioteca de Cláusulas — funcionalidade real.
///
/// Cadastro, edição, ativação/inativação, busca, filtro por aplicabilidade e
/// exclusão de cláusulas padrão. Quando aplicada a um contrato, o contrato
/// recebe uma CÓPIA — alterações aqui NUNCA alteram contratos já emitidos.
class ContractClauseLibraryScreen extends ConsumerStatefulWidget {
  const ContractClauseLibraryScreen({super.key});

  @override
  ConsumerState<ContractClauseLibraryScreen> createState() =>
      _ContractClauseLibraryScreenState();
}

class _ContractClauseLibraryScreenState
    extends ConsumerState<ContractClauseLibraryScreen> {
  late final TextEditingController _queryController;
  String _query = '';
  ContractClauseApplicability? _applicability;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController();
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  List<ContractClauseLibraryItem> _filtered(
    List<ContractClauseLibraryItem> items,
  ) {
    var result = items;
    if (_applicability != null &&
        _applicability != ContractClauseApplicability.todos) {
      result = result
          .where((item) => item.applicability == _applicability)
          .toList(growable: false);
    }
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return result;
    return result
        .where(
          (item) =>
              item.title.toLowerCase().contains(needle) ||
              item.displaySummary.toLowerCase().contains(needle) ||
              item.content.toLowerCase().contains(needle),
        )
        .toList(growable: false);
  }

  Future<void> _addItem() async {
    final result = await showContractClauseFormDialog(
      context: context,
      mode: ContractClauseFormMode.library,
      titleLabel: 'Nova cláusula na biblioteca',
      submitLabel: 'Salvar',
    );
    if (result == null || !mounted) return;

    final outcome = await ref
        .read(contractClauseLibraryProvider.notifier)
        .addItem(
          title: result.title,
          content: result.content,
          summary: result.summary,
          applicability: result.applicability,
        );
    _handleResult(outcome, ContractsFeedback.libraryItemSaved);
  }

  Future<void> _editItem(ContractClauseLibraryItem item) async {
    final result = await showContractClauseFormDialog(
      context: context,
      mode: ContractClauseFormMode.library,
      initialTitle: item.title,
      initialContent: item.content,
      initialSummary: item.summary,
      initialApplicability: item.applicability,
      titleLabel: 'Editar cláusula da biblioteca',
      submitLabel: 'Salvar',
    );
    if (result == null || !mounted) return;

    final outcome = await ref
        .read(contractClauseLibraryProvider.notifier)
        .updateItem(
          id: item.id,
          title: result.title,
          content: result.content,
          summary: result.summary,
          applicability: result.applicability,
        );
    _handleResult(outcome, ContractsFeedback.libraryItemSaved);
  }

  Future<void> _toggleActive(ContractClauseLibraryItem item) async {
    final outcome = await ref
        .read(contractClauseLibraryProvider.notifier)
        .setActive(id: item.id, active: !item.active);
    _handleResult(
      outcome,
      item.active
          ? ContractsFeedback.libraryItemDeactivated
          : ContractsFeedback.libraryItemActivated,
    );
  }

  Future<void> _deleteItem(ContractClauseLibraryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir cláusula'),
          content: Text(
            'Excluir "${item.title}" da biblioteca?\n\n'
            'Contratos que já copiaram esta cláusula não serão alterados.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Voltar'),
            ),
            TextButton(
              key: const Key('contract_library_delete_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final outcome = await ref
        .read(contractClauseLibraryProvider.notifier)
        .deleteItem(item.id);
    _handleResult(outcome, ContractsFeedback.libraryItemDeleted);
  }

  void _handleResult(
    ContractClauseLibraryOperationResult outcome,
    ContractsFeedback successFeedback,
  ) {
    if (!mounted) return;
    switch (outcome.status) {
      case ContractClauseLibraryOperationStatus.success:
      case ContractClauseLibraryOperationStatus.deleted:
        ContractsFeedbackPresenter.showSnackBar(successFeedback);
      case ContractClauseLibraryOperationStatus.validationFailed:
        ContractsFeedbackPresenter.showError(
          outcome.errors.isEmpty
              ? 'Verifique os dados da cláusula.'
              : outcome.errors.first,
        );
      case ContractClauseLibraryOperationStatus.notFound:
        ContractsFeedbackPresenter.showError(
          'Cláusula não encontrada na biblioteca.',
        );
      case ContractClauseLibraryOperationStatus.failure:
        ContractsFeedbackPresenter.showError(
          'Não foi possível concluir a operação. Tente novamente.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(contractClauseLibraryProvider);
    final items = itemsAsync.value ?? const <ContractClauseLibraryItem>[];
    final filtered = _filtered(items);

    return Scaffold(
      appBar: ContractClauseLibraryPageHeader(
        count: items.length,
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
                        child: AppTextField(
                          key: const Key('contract_clause_library_search'),
                          label: 'Buscar cláusula',
                          prefixIcon: const AppIcon(
                            AppIconGlyph.search,
                            size: 20,
                            color: AppColors.secondaryText,
                          ),
                          controller: _queryController,
                          onChanged: (value) =>
                              setState(() => _query = value),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 220,
                        child: SecondaryButton(
                          key: const Key('contract_library_add'),
                          label: 'Nova cláusula',
                          iconWidget: const AppIcon(
                            AppIconGlyph.add,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          onPressed: _addItem,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _ApplicabilityFilterBar(
                    selected: _applicability,
                    onSelected: (value) =>
                        setState(() => _applicability = value),
                  ),
                  const SizedBox(height: 20),
                  if (itemsAsync.isLoading) ...[
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ] else if (items.isEmpty) ...[
                    const _LibraryEmptyState(),
                  ] else if (filtered.isEmpty) ...[
                    const _SearchEmptyState(),
                  ] else ...[
                    for (var i = 0; i < filtered.length; i++) ...[
                      _LibraryItemCard(
                        item: filtered[i],
                        onEdit: () => _editItem(filtered[i]),
                        onToggleActive: () => _toggleActive(filtered[i]),
                        onDelete: () => _deleteItem(filtered[i]),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Ao aplicar uma cláusula a um contrato, o contrato recebe '
                    'uma cópia. Alterações futuras na biblioteca não alteram '
                    'contratos já emitidos.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtro por aplicabilidade/categoria (Todos, Casamento, 15 anos,
/// Corporativo, Show, Formatura, Outro).
class _ApplicabilityFilterBar extends StatelessWidget {
  const _ApplicabilityFilterBar({
    required this.selected,
    required this.onSelected,
  });

  final ContractClauseApplicability? selected;
  final ValueChanged<ContractClauseApplicability?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _FilterChipItem(
          key: const Key('contract_library_filter_todos'),
          label: 'Todos',
          selected: selected == null ||
              selected == ContractClauseApplicability.todos,
          onTap: () => onSelected(null),
        ),
        for (final applicability in ContractClauseApplicability.values)
          if (applicability != ContractClauseApplicability.todos)
            _FilterChipItem(
              key: Key('contract_library_filter_${applicability.storageKey}'),
              label: applicability.label,
              selected: selected == applicability,
              onTap: () => onSelected(applicability),
            ),
      ],
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.mutedWhite;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.14)
              : AppColors.surface.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.5)
                : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class _LibraryItemCard extends StatelessWidget {
  const _LibraryItemCard({
    required this.item,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  final ContractClauseLibraryItem item;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: Key('contract_library_item_${item.id}'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NumberBadge(position: item.position),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.title,
                            style: AppTextStyles.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _ActiveBadge(active: item.active),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.displaySummary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.mutedWhite,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ApplicabilityBadge(applicability: item.applicability),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                key: Key('contract_library_toggle_${item.id}'),
                onPressed: onToggleActive,
                icon: AppIcon(
                  item.active
                      ? AppIconGlyph.eyeOff
                      : AppIconGlyph.eye,
                  size: 16,
                  color: AppColors.mutedWhite,
                ),
                label: Text(item.active ? 'Desativar' : 'Ativar'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.mutedWhite,
                ),
              ),
              IconButton(
                key: Key('contract_library_edit_${item.id}'),
                tooltip: 'Editar',
                onPressed: onEdit,
                icon: const AppIcon(
                  AppIconGlyph.edit,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              IconButton(
                key: Key('contract_library_delete_${item.id}'),
                tooltip: 'Excluir',
                onPressed: onDelete,
                icon: const AppIcon(
                  AppIconGlyph.trash,
                  size: 18,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge({required this.position});

  final int position;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        position.toString().padLeft(2, '0'),
        style: AppTextStyles.titleSmall.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ApplicabilityBadge extends StatelessWidget {
  const _ApplicabilityBadge({required this.applicability});

  final ContractClauseApplicability applicability;

  @override
  Widget build(BuildContext context) {
    if (applicability == ContractClauseApplicability.todos) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.secondaryText.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          'APLICA-SE A: TODOS',
          style: AppTextStyles.caption.copyWith(
            color: AppColors.secondaryText,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Text(
        'APLICA-SE A: ${applicability.label.toUpperCase()}',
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

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.success : AppColors.secondaryText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        active ? 'ATIVA' : 'INATIVA',
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _LibraryEmptyState extends StatelessWidget {
  const _LibraryEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        children: [
          const AppIcon(
            AppIconGlyph.library,
            size: 36,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 12),
          Text(
            'Biblioteca ainda vazia',
            style: AppTextStyles.titleSmall.copyWith(
              color: AppColors.mutedWhite,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Cadastre as cláusulas padrão da sua empresa. Quando aplicadas '
              'a um contrato, elas são copiadas — alterações futuras aqui '
              'nunca alteram contratos já emitidos.',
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

class _SearchEmptyState extends StatelessWidget {
  const _SearchEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        children: [
          const AppIcon(
            AppIconGlyph.search,
            size: 32,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 10),
          Text(
            'Nenhuma cláusula encontrada',
            style: AppTextStyles.titleSmall.copyWith(
              color: AppColors.mutedWhite,
            ),
          ),
        ],
      ),
    );
  }
}
