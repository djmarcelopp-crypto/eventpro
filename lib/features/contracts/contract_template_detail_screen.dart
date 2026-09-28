import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import 'contracts_feedback.dart';
import 'models/contract_clause_library_item.dart';
import 'models/contract_template.dart';
import 'models/contract_template_category.dart';
import 'models/contract_template_clause.dart';
import 'providers/contract_clause_providers.dart';
import 'providers/contract_template_provider.dart';
import 'widgets/contract_template_detail_page_header.dart';

/// Detalhe/editor de um MODELO DE CONTRATO.
///
/// Mostra nome, descrição, categoria, status e a composição ordenada de
/// cláusulas (referências à Biblioteca). Permite adicionar/remover/reordenar
/// cláusulas da Biblioteca e salvar. Ao criar um contrato a partir do modelo,
/// as cláusulas são COPIADAS — nunca há vínculo mutável.
class ContractTemplateDetailScreen extends ConsumerStatefulWidget {
  const ContractTemplateDetailScreen({super.key, this.templateId});

  /// Modelo existente em modo edição; `null` abre um novo modelo.
  final String? templateId;

  @override
  ConsumerState<ContractTemplateDetailScreen> createState() =>
      _ContractTemplateDetailScreenState();
}

class _ContractTemplateDetailScreenState
    extends ConsumerState<ContractTemplateDetailScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  ContractTemplateCategory _category = ContractTemplateCategory.geral;
  bool _active = true;
  List<ContractTemplateClause> _clauses = const [];
  bool _hydrated = false;
  bool _saving = false;

  bool get _isNew => widget.templateId == null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _hydrateFrom(ContractTemplate template) {
    if (_hydrated) return;
    _hydrated = true;
    _nameController.text = template.name;
    _descriptionController.text = template.description ?? '';
    _category = template.category;
    _active = template.active;
    _clauses = List<ContractTemplateClause>.from(template.clauses);
  }

  Future<void> _openLibraryPicker(
    List<ContractClauseLibraryItem> library,
  ) async {
    final usedIds = {for (final clause in _clauses) clause.libraryClauseId};
    final available = library
        .where((item) => !usedIds.contains(item.id))
        .toList();
    final selected = await showModalBottomSheet<ContractClauseLibraryItem>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (context) {
        return _LibraryClausePicker(available: available);
      },
    );
    if (selected == null || !mounted) return;

    final now = DateTime.now();
    setState(() {
      _clauses = [
        ..._clauses,
        ContractTemplateClause(
          templateId: widget.templateId ?? '',
          libraryClauseId: selected.id,
          position: _clauses.length + 1,
          isMandatory: true,
          createdAt: now,
          updatedAt: now,
        ),
      ];
    });
  }

  void _removeClause(int index) {
    setState(() {
      final next = List<ContractTemplateClause>.from(_clauses)..removeAt(index);
      _clauses = _renumber(next);
    });
  }

  void _moveClause(int index, int targetIndex) {
    if (targetIndex < 0 || targetIndex >= _clauses.length) return;
    setState(() {
      final next = List<ContractTemplateClause>.from(_clauses);
      final moved = next.removeAt(index);
      next.insert(targetIndex, moved);
      _clauses = _renumber(next);
    });
  }

  void _toggleMandatory(int index) {
    setState(() {
      final next = List<ContractTemplateClause>.from(_clauses);
      next[index] = next[index].copyWith(
        isMandatory: !next[index].isMandatory,
        updatedAt: DateTime.now(),
      );
      _clauses = _renumber(next);
    });
  }

  List<ContractTemplateClause> _renumber(List<ContractTemplateClause> clauses) {
    return [
      for (var i = 0; i < clauses.length; i++)
        clauses[i].copyWith(position: i + 1),
    ];
  }

  Future<void> _save() async {
    final now = DateTime.now();
    final existing = ref
        .read(contractTemplateProvider.notifier)
        .findById(widget.templateId ?? '');

    final ContractTemplate draft;
    if (_isNew) {
      final current = ref.read(contractTemplateProvider).value ?? const [];
      var maxOrder = 0;
      for (final template in current) {
        if (template.sortOrder > maxOrder) maxOrder = template.sortOrder;
      }
      draft = ContractTemplate(
        id: '',
        name: _nameController.text,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        active: true,
        category: _category,
        sortOrder: maxOrder + 1,
        clauses: _clauses,
        createdAt: now,
        updatedAt: now,
      );
    } else {
      draft =
          (existing ??
                  ContractTemplate(
                    id: widget.templateId!,
                    name: _nameController.text,
                    createdAt: now,
                    updatedAt: now,
                  ))
              .copyWith(
                name: _nameController.text,
                description: _descriptionController.text.trim().isEmpty
                    ? null
                    : _descriptionController.text.trim(),
                active: _active,
                category: _category,
                clauses: _clauses,
                updatedAt: now,
              );
    }

    setState(() => _saving = true);
    final result = _isNew
        ? await ref.read(contractTemplateProvider.notifier).addTemplate(draft)
        : await ref
              .read(contractTemplateProvider.notifier)
              .updateTemplate(draft);
    setState(() => _saving = false);

    if (!mounted) return;
    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(
        _isNew
            ? ContractsFeedback.templateCreated
            : ContractsFeedback.templateUpdated,
      );
      Navigator.of(context).pop(true);
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.templateWriteError(result),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final templateAsync = _isNew
        ? null
        : ref.watch(
            contractTemplateProvider.select(
              (templates) => templates.value
                  ?.where((t) => t.id == widget.templateId)
                  .firstOrNull,
            ),
          );
    if (templateAsync == null && !_isNew) {
      return Scaffold(
        appBar: ContractTemplateDetailPageHeader(
          onBack: () => Navigator.maybePop(context),
          isNew: _isNew,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (templateAsync != null && !_hydrated) {
      _hydrateFrom(templateAsync);
    }

    final library = ref.watch(contractClauseLibraryProvider).value ?? const [];

    return Scaffold(
      appBar: ContractTemplateDetailPageHeader(
        onBack: () => Navigator.maybePop(context),
        isNew: _isNew,
      ),
      body: ListView(
        key: const Key('contract_template_detail_list'),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'INFORMAÇÕES DO MODELO',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                          ),
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          key: const Key('contract_template_form_name'),
                          label: 'Nome do modelo',
                          controller: _nameController,
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          key: const Key('contract_template_form_description'),
                          label: 'Descrição curta',
                          controller: _descriptionController,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<ContractTemplateCategory>(
                          key: const Key('contract_template_form_category'),
                          initialValue: _category,
                          decoration: const InputDecoration(
                            labelText: 'Categoria',
                          ),
                          items: [
                            for (final category
                                in ContractTemplateCategory.values)
                              DropdownMenuItem(
                                value: category,
                                child: Text(category.label),
                              ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _category = value);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Status',
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _active
                                    ? 'Modelo ativo — disponível ao gerar contratos'
                                    : 'Modelo inativo — oculto ao gerar contratos',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          key: const Key('contract_template_form_active'),
                          value: _active,
                          activeTrackColor: AppColors.primary,
                          onChanged: (value) {
                            if (_isNew) return;
                            setState(() => _active = value);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'CLÁUSULAS DO MODELO • ${_clauses.length}',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.8,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              key: const Key('contract_template_add_clause'),
                              onPressed: library.isEmpty
                                  ? null
                                  : () => _openLibraryPicker(library),
                              icon: const AppIcon(
                                AppIconGlyph.add,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              label: const Text('Adicionar da biblioteca'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'A composição referencia cláusulas da Biblioteca. '
                          'Alterações aqui não alteram a Biblioteca nem '
                          'contratos já gerados.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_clauses.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            alignment: Alignment.center,
                            child: Text(
                              'Nenhuma cláusula neste modelo.',
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          )
                        else
                          for (var i = 0; i < _clauses.length; i++)
                            _ClauseRow(
                              index: i,
                              clause: _clauses[i],
                              libraryById: {
                                for (final item in library) item.id: item,
                              },
                              onRemove: () => _removeClause(i),
                              onMoveUp: i == 0
                                  ? null
                                  : () => _moveClause(i, i - 1),
                              onMoveDown: i == _clauses.length - 1
                                  ? null
                                  : () => _moveClause(i, i + 1),
                              onToggleMandatory: () => _toggleMandatory(i),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          key: const Key('contract_template_form_cancel'),
                          label: 'Cancelar',
                          onPressed: _saving
                              ? null
                              : () => Navigator.maybePop(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PrimaryButton(
                          key: const Key('contract_template_form_save'),
                          label: 'Salvar modelo',
                          isLoading: _saving,
                          onPressed: _save,
                        ),
                      ),
                    ],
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

class _ClauseRow extends StatelessWidget {
  const _ClauseRow({
    required this.index,
    required this.clause,
    required this.libraryById,
    required this.onRemove,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onToggleMandatory,
  });

  final int index;
  final ContractTemplateClause clause;
  final Map<String, ContractClauseLibraryItem> libraryById;
  final VoidCallback onRemove;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onToggleMandatory;

  @override
  Widget build(BuildContext context) {
    final libraryItem = libraryById[clause.libraryClauseId];
    final title = libraryItem?.title ?? 'Cláusula indisponível';
    final summary = libraryItem?.summary;

    return Container(
      key: Key('contract_template_clause_row_${clause.libraryClauseId}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '${index + 1}'.padLeft(2, '0'),
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (summary != null && summary.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 6),
                GestureDetector(
                  key: Key(
                    'contract_template_clause_mandatory_${clause.libraryClauseId}',
                  ),
                  onTap: onToggleMandatory,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color:
                          (clause.isMandatory
                                  ? AppColors.primary
                                  : AppColors.secondaryText)
                              .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color:
                            (clause.isMandatory
                                    ? AppColors.primary
                                    : AppColors.secondaryText)
                                .withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      clause.isMandatory ? 'OBRIGATÓRIA' : 'OPCIONAL',
                      style: AppTextStyles.caption.copyWith(
                        color: clause.isMandatory
                            ? AppColors.primary
                            : AppColors.secondaryText,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('contract_template_clause_up_${clause.libraryClauseId}'),
            icon: const AppIcon(
              AppIconGlyph.arrowUp,
              size: 20,
              color: AppColors.secondaryText,
            ),
            tooltip: 'Mover para cima',
            onPressed: onMoveUp,
          ),
          IconButton(
            key: Key('contract_template_clause_down_${clause.libraryClauseId}'),
            icon: const AppIcon(
              AppIconGlyph.arrowDown,
              size: 20,
              color: AppColors.secondaryText,
            ),
            tooltip: 'Mover para baixo',
            onPressed: onMoveDown,
          ),
          IconButton(
            key: Key(
              'contract_template_clause_remove_${clause.libraryClauseId}',
            ),
            icon: const AppIcon(
              AppIconGlyph.remove,
              size: 20,
              color: AppColors.error,
            ),
            tooltip: 'Remover cláusula',
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _LibraryClausePicker extends StatefulWidget {
  const _LibraryClausePicker({required this.available});

  final List<ContractClauseLibraryItem> available;

  @override
  State<_LibraryClausePicker> createState() => _LibraryClausePickerState();
}

class _LibraryClausePickerState extends State<_LibraryClausePicker> {
  String _query = '';
  late final TextEditingController _queryController;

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

  @override
  Widget build(BuildContext context) {
    final needle = _query.trim().toLowerCase();
    final filtered = widget.available
        .where(
          (item) =>
              needle.isEmpty ||
              item.title.toLowerCase().contains(needle) ||
              (item.summary ?? '').toLowerCase().contains(needle),
        )
        .toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                children: [
                  Text(
                    'Adicionar cláusula da Biblioteca',
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    key: const Key('contract_template_clause_search'),
                    label: 'Buscar cláusula',
                    controller: _queryController,
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ],
              ),
            ),
            const Divider(color: AppColors.border, height: 1),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'Nenhuma cláusula disponível.',
                        style: TextStyle(color: AppColors.secondaryText),
                      ),
                    )
                  : ListView.separated(
                      key: const Key('contract_template_clause_picker_list'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return InkWell(
                          key: Key('contract_template_clause_pick_${item.id}'),
                          onTap: () => Navigator.of(context).pop(item),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (item.summary != null &&
                                    item.summary!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.summary!,
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.secondaryText,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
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
