import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_empty_state.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import 'models/team_role.dart';
import 'providers/team_role_provider.dart';
import 'team_feedback.dart';
import 'widgets/team_page_header.dart';
import 'widgets/team_role_form_dialog.dart';

class TeamRolesScreen extends ConsumerWidget {
  const TeamRolesScreen({super.key});

  static const _maxContentWidth = 960.0;

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final draft = await showTeamRoleFormDialog(context: context);
    if (draft == null) {
      return;
    }
    final result = await ref.read(teamRoleProvider.notifier).addRole(draft);
    if (!result.isSuccess) {
      TeamFeedbackPresenter.showError(
        TeamFeedbackPresenter.roleWriteError(result),
      );
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TeamFeedbackPresenter.showSnackBar(TeamFeedback.roleCreated);
    });
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, TeamRole role) async {
    final draft = await showTeamRoleFormDialog(
      context: context,
      existing: role,
    );
    if (draft == null) {
      return;
    }
    final result = await ref.read(teamRoleProvider.notifier).updateRole(draft);
    if (!result.isSuccess) {
      TeamFeedbackPresenter.showError(
        TeamFeedbackPresenter.roleWriteError(result),
      );
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TeamFeedbackPresenter.showSnackBar(TeamFeedback.roleUpdated);
    });
  }

  Future<void> _toggleActive(WidgetRef ref, TeamRole role) async {
    final notifier = ref.read(teamRoleProvider.notifier);
    final result = role.active
        ? await notifier.deactivateRole(role.id)
        : await notifier.activateRole(role.id);
    if (!result.isSuccess) {
      TeamFeedbackPresenter.showError(
        TeamFeedbackPresenter.roleWriteError(result),
      );
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TeamFeedbackPresenter.showSnackBar(
        role.active ? TeamFeedback.roleDeactivated : TeamFeedback.roleActivated,
      );
    });
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    TeamRole role,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir função'),
          content: Text('Excluir "${role.name}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('team_role_delete_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }

    final result = await ref
        .read(teamRoleProvider.notifier)
        .deleteRole(role.id);
    if (!result.isDeleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        TeamFeedbackPresenter.showError(
          TeamFeedbackPresenter.roleDeleteError(result),
        );
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      TeamFeedbackPresenter.showSnackBar(TeamFeedback.roleDeleted);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rolesAsync = ref.watch(teamRoleProvider);

    return Scaffold(
      appBar: TeamPageHeader(
        title: 'FUNÇÕES',
        count: rolesAsync.value?.length ?? 0,
        onBack: () => context.pop(),
        actions: [
          AppHeaderAction(
            key: const Key('team_role_new_button'),
            glyph: AppIconGlyph.add,
            tooltip: 'Nova função',
            onPressed: () => _create(context, ref),
          ),
        ],
      ),
      body: rolesAsync.when(
        data: (roles) {
          if (roles.isEmpty) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppEmptyState(
                    icon: Icons.badge_outlined,
                    title: 'Nenhuma função cadastrada',
                    message:
                        'Cadastre as funções da equipe para organizar os colaboradores.',
                    primaryActionLabel: 'Nova função',
                    primaryActionKey: const Key('team_role_empty_new_button'),
                    onPrimaryAction: () => _create(context, ref),
                  ),
                ),
              ),
            );
          }
          return ListView.separated(
            key: const Key('team_role_list'),
            padding: const EdgeInsets.all(24),
            itemCount: roles.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, index) {
              final role = roles[index];
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _edit(context, ref, role),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const AppIcon(
                                AppIconGlyph.tag,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    role.name,
                                    style: AppTextStyles.titleSmall.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (role.description != null &&
                                      role.description!.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      role.description!,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.secondaryText,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            _RoleStatusChip(active: role.active),
                            IconButton(
                              key: Key('team_role_edit_${role.id}'),
                              tooltip: 'Editar',
                              onPressed: () => _edit(context, ref, role),
                              icon: const AppIcon(
                                AppIconGlyph.edit,
                                size: 18,
                                color: AppColors.white,
                              ),
                            ),
                            IconButton(
                              key: Key('team_role_toggle_${role.id}'),
                              tooltip: role.active ? 'Desativar' : 'Ativar',
                              onPressed: () => _toggleActive(ref, role),
                              icon: AppIcon(
                                role.active
                                    ? AppIconGlyph.toggleOn
                                    : AppIconGlyph.toggleOff,
                                size: 20,
                                color: role.active
                                    ? AppColors.success
                                    : AppColors.white.withValues(alpha: 0.5),
                              ),
                            ),
                            IconButton(
                              key: Key('team_role_delete_${role.id}'),
                              tooltip: 'Excluir',
                              onPressed: () => _delete(context, ref, role),
                              icon: const AppIcon(
                                AppIconGlyph.trash,
                                size: 18,
                                color: AppColors.error,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: 'Não foi possível carregar as funções.',
          onRetry: () => ref.read(teamRoleProvider.notifier).reload(),
        ),
      ),
    );
  }
}

class _RoleStatusChip extends StatelessWidget {
  const _RoleStatusChip({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active
        ? AppColors.success
        : AppColors.white.withValues(alpha: 0.5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        active ? 'Ativa' : 'Inativa',
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
