import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import '../quotes/utils/quote_money_display.dart';
import 'models/team_member.dart';
import 'models/team_member_status.dart';
import 'providers/team_image_services_provider.dart';
import 'providers/team_member_provider.dart';
import 'providers/team_role_provider.dart';
import 'team_feedback.dart';
import 'utils/team_member_deletion_coordinator.dart';
import 'widgets/team_image_view.dart';
import 'widgets/team_page_header.dart';
import 'widgets/team_professional_rating.dart';

class TeamMemberDetailScreen extends ConsumerWidget {
  const TeamMemberDetailScreen({super.key, required this.memberId});

  final String memberId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir colaborador'),
          content: const Text(
            'Esta ação remove o colaborador da equipe e a foto associada. '
            'Continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('team_member_delete_confirm_button'),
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

    await TeamMemberDeletionCoordinator.deletePermanently(
      memberId: memberId,
      notifier: ref.read(teamMemberProvider.notifier),
      imageStorage: ref.read(teamImageStorageProvider),
    );

    if (!context.mounted) {
      return;
    }

    final member = ref.read(teamMemberProvider.notifier).findById(memberId);
    if (member != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          return;
        }
        TeamFeedbackPresenter.showError(
          'Não foi possível excluir o colaborador. Tente novamente.',
        );
      });
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) {
        return;
      }
      context.go(AppRoutes.team);
      TeamFeedbackPresenter.showSnackBar(TeamFeedback.memberDeleted);
    });
  }

  Future<void> _addPhoto(
    BuildContext context,
    WidgetRef ref,
    TeamMember member,
  ) async {
    final picker = ref.read(teamImagePickerProvider);
    final pickResult = await picker.pickImage();
    if (pickResult == null || !context.mounted) {
      return;
    }

    final storage = ref.read(teamImageStorageProvider);
    final stagedReference = await storage.stageFromPick(
      bytes: pickResult.bytes,
      extension: pickResult.extension,
    );

    final committedReference = await storage.commitStaged(
      stagedReference: stagedReference,
      ownerId: member.id,
    );

    final updated = member.copyWith(photoReference: committedReference);
    final result = await ref
        .read(teamMemberProvider.notifier)
        .updateMember(updated);

    if (!result.isSuccess && context.mounted) {
      await storage.deleteCommitted(committedReference);
      TeamFeedbackPresenter.showError(
        TeamFeedbackPresenter.memberWriteError(result),
      );
      return;
    }

    if (context.mounted) {
      TeamFeedbackPresenter.showSnackBar(TeamFeedback.memberUpdated);
    }
  }

  Color _statusColor(TeamMemberStatus status) => switch (status) {
    TeamMemberStatus.active => AppColors.success,
    TeamMemberStatus.unavailable => AppColors.warning,
    TeamMemberStatus.inactive => AppColors.white.withValues(alpha: 0.5),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(teamMemberProvider);
    final roles = ref.watch(teamRoleProvider).value ?? const [];

    return Scaffold(
      appBar: TeamPageHeader(
        title: 'DETALHE DO COLABORADOR',
        onBack: () => context.pop(),
        actions: [
          AppHeaderAction(
            key: const Key('team_member_edit_button'),
            glyph: AppIconGlyph.edit,
            tooltip: 'Editar',
            onPressed: () => context.push(AppRoutes.teamEdit(memberId)),
          ),
          AppHeaderAction(
            key: const Key('team_member_delete_button'),
            glyph: AppIconGlyph.trash,
            tooltip: 'Excluir',
            onPressed: () => _delete(context, ref),
          ),
        ],
      ),
      body: membersAsync.when(
        data: (members) {
          final member = members
              .where((item) => item.id == memberId)
              .firstOrNull;
          if (member == null) {
            return const AppErrorState(message: 'Colaborador não encontrado.');
          }
          final roleName =
              roles
                  .where((role) => role.id == member.roleId)
                  .map((role) => role.name)
                  .firstOrNull ??
              '—';

          return _TeamMemberDetailBody(
            member: member,
            roleName: roleName,
            statusColor: _statusColor(member.status),
            onAddPhoto: () => _addPhoto(context, ref, member),
          );
        },
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: 'Não foi possível carregar o colaborador.',
          onRetry: () => ref.read(teamMemberProvider.notifier).reload(),
        ),
      ),
    );
  }
}

class _TeamMemberDetailBody extends StatelessWidget {
  const _TeamMemberDetailBody({
    required this.member,
    required this.roleName,
    required this.statusColor,
    required this.onAddPhoto,
  });

  final TeamMember member;
  final String roleName;
  final Color statusColor;
  final VoidCallback onAddPhoto;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero: foto (ou avatar com iniciais) + identificação.
                  AppCard(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: wide
                          ? Row(
                              children: [
                                _HeroPhoto(
                                  member: member,
                                  onAddPhoto: onAddPhoto,
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: _HeroIdentity(
                                    member: member,
                                    roleName: roleName,
                                    statusColor: statusColor,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _HeroPhoto(
                                  member: member,
                                  onAddPhoto: onAddPhoto,
                                ),
                                const SizedBox(height: 16),
                                _HeroIdentity(
                                  member: member,
                                  roleName: roleName,
                                  statusColor: statusColor,
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, inner) {
                      final infoCard = _SectionCard(
                        title: 'INFORMAÇÕES',
                        children: [
                          _DetailRow(label: 'Função', value: roleName),
                          _DetailRow(
                            label: 'Status',
                            value: member.status.label,
                          ),
                          _DetailRow(
                            label: 'Diária',
                            value: QuoteMoneyDisplay.format(member.dailyRate),
                            highlight: true,
                          ),
                          if (member.observations.trim().isNotEmpty)
                            _DetailRow(
                              label: 'Observações',
                              value: member.observations,
                            ),
                        ],
                      );
                      final contactCard = _SectionCard(
                        title: 'CONTATO',
                        children: [
                          _DetailRow(label: 'Telefone', value: member.phone),
                          if (member.email != null && member.email!.isNotEmpty)
                            _DetailRow(label: 'E-mail', value: member.email!),
                        ],
                      );

                      if (inner.maxWidth >= 720) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: infoCard),
                            const SizedBox(width: 16),
                            Expanded(child: contactCard),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          infoCard,
                          const SizedBox(height: 16),
                          contactCard,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'AVALIAÇÃO PROFISSIONAL',
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          TeamProfessionalRatingStars(
                            rating: member.professionalRating,
                          ),
                          TeamProfessionalRatingLabel(
                            rating: member.professionalRating,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'PAGAMENTO',
                    children: [
                      if (!member.hasPaymentData)
                        _DetailRow(
                          label: 'Dados bancários',
                          value: 'Não informado',
                        )
                      else ...[
                        if (member.pix != null && member.pix!.isNotEmpty)
                          _DetailRow(label: 'PIX', value: member.pix!),
                        if (member.pixHolderName != null &&
                            member.pixHolderName!.isNotEmpty)
                          _DetailRow(
                            label: 'Titular do PIX',
                            value: member.pixHolderName!,
                          ),
                        if (member.bank != null && member.bank!.isNotEmpty)
                          _DetailRow(label: 'Banco', value: member.bank!),
                        if (member.agency != null && member.agency!.isNotEmpty)
                          _DetailRow(label: 'Agência', value: member.agency!),
                        if (member.account != null &&
                            member.account!.isNotEmpty)
                          _DetailRow(label: 'Conta', value: member.account!),
                        if (member.accountType != null)
                          _DetailRow(
                            label: 'Tipo de conta',
                            value: member.accountType!.label,
                          ),
                        if (member.accountHolderType != null)
                          _DetailRow(
                            label: 'Tipo de titular',
                            value: member.accountHolderType!.label,
                          ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({required this.member, required this.onAddPhoto});

  final TeamMember member;
  final VoidCallback onAddPhoto;

  @override
  Widget build(BuildContext context) {
    return TeamMemberPhotoView(
      name: member.name,
      photoReference: member.photoReference,
      width: 280,
      height: 200,
      borderRadius: 14,
      showAddPhotoAction: member.photoReference == null,
      onAddPhoto: onAddPhoto,
    );
  }
}

class _HeroIdentity extends StatelessWidget {
  const _HeroIdentity({
    required this.member,
    required this.roleName,
    required this.statusColor,
  });

  final TeamMember member;
  final String roleName;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          member.name,
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 26),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 6),
        Text(
          roleName,
          style: AppTextStyles.bodyLarge.copyWith(
            color: AppColors.white.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 14),
        _StatusBadge(label: member.status.label, color: statusColor),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2.2,
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: AppTextStyles.caption.copyWith(
            color: AppColors.white.withValues(alpha: 0.6),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: highlight
              ? AppTextStyles.headlineMedium.copyWith(
                  fontSize: 20,
                  color: AppColors.primary,
                )
              : AppTextStyles.bodyMedium,
        ),
      ],
    );
  }
}
