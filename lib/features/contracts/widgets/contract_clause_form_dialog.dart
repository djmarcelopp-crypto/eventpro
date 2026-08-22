import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_text_field.dart';
import '../models/contract_clause_applicability.dart';

/// Modo do formulário de cláusula.
///
/// - [ContractClauseFormMode.contract]: usado no editor do contrato (apenas
///   título + conteúdo).
/// - [ContractClauseFormMode.library]: usado na biblioteca (também permite
///   resumo curto e aplicabilidade/categoria).
enum ContractClauseFormMode { contract, library }

/// Resultado do formulário de cláusula (título + conteúdo + opcionais).
class ContractClauseFormResult {
  const ContractClauseFormResult({
    required this.title,
    required this.content,
    this.summary,
    this.applicability = ContractClauseApplicability.todos,
  });

  final String title;
  final String content;
  final String? summary;
  final ContractClauseApplicability applicability;
}

/// Diálogo reutilizável para criar/editar uma cláusula (editor de contrato e
/// biblioteca). Valida título e conteúdo obrigatórios.
Future<ContractClauseFormResult?> showContractClauseFormDialog({
  required BuildContext context,
  String? initialTitle,
  String? initialContent,
  String? initialSummary,
  ContractClauseApplicability initialApplicability =
      ContractClauseApplicability.todos,
  ContractClauseFormMode mode = ContractClauseFormMode.contract,
  required String titleLabel,
  required String submitLabel,
}) {
  return showDialog<ContractClauseFormResult>(
    context: context,
    builder: (dialogContext) {
      return _ContractClauseFormDialog(
        initialTitle: initialTitle,
        initialContent: initialContent,
        initialSummary: initialSummary,
        initialApplicability: initialApplicability,
        mode: mode,
        titleLabel: titleLabel,
        submitLabel: submitLabel,
      );
    },
  );
}

class _ContractClauseFormDialog extends StatefulWidget {
  const _ContractClauseFormDialog({
    required this.titleLabel,
    required this.submitLabel,
    required this.mode,
    this.initialTitle,
    this.initialContent,
    this.initialSummary,
    this.initialApplicability = ContractClauseApplicability.todos,
  });

  final String titleLabel;
  final String submitLabel;
  final ContractClauseFormMode mode;
  final String? initialTitle;
  final String? initialContent;
  final String? initialSummary;
  final ContractClauseApplicability initialApplicability;

  @override
  State<_ContractClauseFormDialog> createState() =>
      _ContractClauseFormDialogState();
}

class _ContractClauseFormDialogState extends State<_ContractClauseFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final TextEditingController _summaryController;
  final _formKey = GlobalKey<FormState>();
  late ContractClauseApplicability _applicability;

  bool get _isLibrary => widget.mode == ContractClauseFormMode.library;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle ?? '');
    _contentController = TextEditingController(
      text: widget.initialContent ?? '',
    );
    _summaryController = TextEditingController(
      text: widget.initialSummary ?? '',
    );
    _applicability = widget.initialApplicability;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    _summaryController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      ContractClauseFormResult(
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        summary: _isLibrary ? _summaryController.text.trim() : null,
        applicability: _applicability,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.titleLabel,
        style: AppTextStyles.titleMedium,
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  key: const Key('contract_clause_form_title'),
                  label: 'Título da cláusula',
                  controller: _titleController,
                  validator: (value) =>
                      (value == null || value.trim().isEmpty)
                          ? 'Informe o título'
                          : null,
                  maxLength: 120,
                ),
                const SizedBox(height: 12),
                if (_isLibrary) ...[
                  AppTextField(
                    key: const Key('contract_clause_form_summary'),
                    label: 'Resumo / descrição curta (opcional)',
                    controller: _summaryController,
                    maxLines: 2,
                    maxLength: 160,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ContractClauseApplicability>(
                    key: const Key('contract_clause_form_applicability'),
                    initialValue: _applicability,
                    decoration: _dropdownDecoration(
                      label: 'Aplicabilidade / categoria',
                    ),
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.white,
                      fontSize: 14,
                    ),
                    dropdownColor: AppColors.surface,
                    items: [
                      for (final applicability
                          in ContractClauseApplicability.values)
                        DropdownMenuItem<ContractClauseApplicability>(
                          value: applicability,
                          child: Text(applicability.label),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _applicability = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                AppTextField(
                  key: const Key('contract_clause_form_content'),
                  label: 'Conteúdo da cláusula',
                  controller: _contentController,
                  maxLines: 8,
                  validator: (value) =>
                      (value == null || value.trim().isEmpty)
                          ? 'Informe o conteúdo'
                          : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('contract_clause_form_submit'),
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
          ),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }

  InputDecoration _dropdownDecoration({required String label}) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: AppColors.primary.withValues(alpha: 0.8),
          width: 1,
        ),
      ),
      labelStyle: AppTextStyles.bodyMedium.copyWith(
        color: AppColors.secondaryText,
        fontSize: 13,
      ),
    );
  }
}
