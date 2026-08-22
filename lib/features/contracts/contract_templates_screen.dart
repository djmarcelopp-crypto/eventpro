import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import 'contracts_feedback.dart';
import 'models/contract_template.dart';
import 'providers/contract_template_provider.dart';
import 'widgets/contract_templates_page_header.dart';

/// MODELOS DE CONTRATO — listagem premium com cards.
///
/// Cada card mostra nome, descrição, categoria, quantidade de cláusulas e
/// status ATIVO/INATIVO, com ações EDITAR, DUPLICAR e ATIVAR/DESATIVAR.
class ContractTemplatesScreen extends ConsumerWidget {
  const ContractTemplatesScreen({super.key});

  void _openDetail(BuildContext context, {String? templateId}) {
    context.push(AppRoutes.contractTemplateDetail(templateId));
  }

  Future<void> _duplicate(BuildContext context, WidgetRef ref, String id) async {
    final result = await ref
        .read(contractTemplateProvider.notifier)
        .duplicateTemplate(id);
    if (!context.mounted) return;
    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(
        ContractsFeedback.templateDuplicated,
      );
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.templateWriteError(result),
      );
    }
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    ContractTemplate template,
  ) async {
    final result = await ref
        .read(contractTemplateProvider.notifier)
        .setActive(template.id, active: !template.active);
    if (!context.mounted) return;
    if (result.isSuccess) {
      ContractsFeedbackPresenter.showSnackBar(
        template.active
            ? ContractsFeedback.templateDeactivated
            : ContractsFeedback.templateActivated,
      );
    } else {
      ContractsFeedbackPresenter.showError(
        ContractsFeedbackPresenter.templateWriteError(result),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typesAsync = ref.watch(contractTemplateProvider);

    return Scaffold(
      appBar: ContractTemplatesPageHeader(
        count: typesAsync.value?.length ?? 0,
        onBack: () => Navigator.maybePop(context),
        onAdd: () => _openDetail(context),
      ),
      body: typesAsync.when(
        data: (templates) {
          return ListView(
            key: const Key('contract_templates_list'),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PrimaryButton(
                        key: const Key('contract_template_new_button'),
                        label: '+ NOVO MODELO',
                        onPressed: () => _openDetail(context),
                      ),
                      const SizedBox(height: 20),
                      if (templates.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 64),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              const AppIcon(
                                AppIconGlyph.documents,
                                size: 40,
                                color: AppColors.secondaryText,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Nenhum modelo cadastrado',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        for (final template in templates) ...[
                          _TemplateCard(
                            template: template,
                            onEdit: () => _openDetail(
                              context,
                              templateId: template.id,
                            ),
                            onDuplicate: () =>
                                _duplicate(context, ref, template.id),
                            onToggleActive: () =>
                                _toggleActive(context, ref, template),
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
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.onEdit,
    required this.onDuplicate,
    required this.onToggleActive,
  });

  final ContractTemplate template;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 64,
                decoration: BoxDecoration(
                  color: template.active
                      ? AppColors.primary
                      : AppColors.secondaryText,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            template.name,
                            style: AppTextStyles.titleMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _TemplateStatusBadge(active: template.active),
                      ],
                    ),
                    if (template.description?.isNotEmpty == true) ...[
                      const SizedBox(height: 4),
                      Text(
                        template.description!,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.secondaryText,
                          fontSize: 13,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _TemplateMetaChip(
                          label: template.category.label,
                          icon: const AppIcon(
                            AppIconGlyph.tag,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          color: AppColors.primary,
                        ),
                        _TemplateMetaChip(
                          label: '${template.clauseCount} '
                              '${template.clauseCount == 1 ? 'cláusula' : 'cláusulas'}',
                          icon: const AppIcon(
                            AppIconGlyph.library,
                            size: 13,
                            color: AppColors.white,
                          ),
                          color: AppColors.white,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: Key('contract_template_edit_${template.id}'),
                icon: const AppIcon(
                  AppIconGlyph.edit,
                  size: 20,
                  color: AppColors.primary,
                ),
                tooltip: 'Editar modelo',
                onPressed: onEdit,
              ),
              IconButton(
                key: Key('contract_template_duplicate_${template.id}'),
                icon: AppIcon(
                  AppIconGlyph.copy,
                  size: 20,
                  color: AppColors.secondaryText,
                ),
                tooltip: 'Duplicar modelo',
                onPressed: onDuplicate,
              ),
              IconButton(
                key: Key('contract_template_toggle_${template.id}'),
                icon: AppIcon(
                  template.active
                      ? AppIconGlyph.toggleOn
                      : AppIconGlyph.toggleOff,
                  size: 22,
                  color: template.active
                      ? AppColors.success
                      : AppColors.secondaryText,
                ),
                tooltip: template.active
                    ? 'Desativar modelo'
                    : 'Ativar modelo',
                onPressed: onToggleActive,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateMetaChip extends StatelessWidget {
  const _TemplateMetaChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final Widget icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TemplateStatusBadge extends StatelessWidget {
  const _TemplateStatusBadge({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.success : AppColors.secondaryText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        active ? 'ATIVO' : 'INATIVO',
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
