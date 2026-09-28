import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/contract_clause.dart';
import '../models/contract_status.dart';
import '../providers/contract_clause_providers.dart';

/// Section "CLÁUSULAS DO CONTRATO" no detalhe — modo leitura/resumo.
///
/// A edição acontece exclusivamente no editor completo do contrato; aqui
/// apenas o conteúdo é exibido.
/// Contratos ENVIADOS exibem aviso de leitura; ASSINADOS ficam congelados.
class ContractClausesSection extends ConsumerWidget {
  const ContractClausesSection({
    super.key,
    required this.contractId,
    required this.contractStatus,
    this.onAddRecommendedClauses,
  });

  final String contractId;
  final ContractStatus contractStatus;

  /// Ação "ADICIONAR CLÁUSULAS RECOMENDADAS" para contratos sem cláusulas
  /// (rascunho/gerado). Quando nula, o estado vazio não exibe o botão.
  final VoidCallback? onAddRecommendedClauses;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFrozen = contractStatus == ContractStatus.signed;
    final editable =
        contractStatus == ContractStatus.draft ||
        contractStatus == ContractStatus.generated;

    final clausesAsync = ref.watch(contractClauseProvider(contractId));
    final clauses = clausesAsync.value ?? const <ContractClause>[];

    return AppCard(
      key: const Key('contract_clauses_section'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                'CLÁUSULAS DO CONTRATO',
                style: AppTextStyles.titleSmall.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Contrato de prestação de serviços de eventos',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 20),
          if (isFrozen) ...[
            const _FrozenNotice(),
            const SizedBox(height: 16),
          ] else if (!editable) ...[
            const _ReadOnlyNotice(),
            const SizedBox(height: 16),
          ],
          if (clausesAsync.isLoading) ...[
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          ] else if (clauses.isEmpty) ...[
            _ClausesEmptyState(
              canAddRecommended: editable,
              onAddRecommendedClauses: onAddRecommendedClauses,
            ),
          ] else ...[
            for (var i = 0; i < clauses.length; i++) ...[
              _ClauseReadRow(clause: clauses[i]),
              if (i < clauses.length - 1)
                const Divider(height: 1, color: AppColors.border),
            ],
          ],
        ],
      ),
    );
  }
}

class _FrozenNotice extends StatelessWidget {
  const _FrozenNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('contract_detail_frozen_notice'),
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
      key: const Key('contract_detail_readonly_notice'),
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
              'Este contrato já foi enviado ao cliente. O conteúdo não pode '
              'ser alterado diretamente; mudanças futuras por aditivo/revisão.',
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

class _ClausesEmptyState extends StatelessWidget {
  const _ClausesEmptyState({
    this.canAddRecommended = false,
    this.onAddRecommendedClauses,
  });

  final bool canAddRecommended;
  final VoidCallback? onAddRecommendedClauses;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        children: [
          const AppIcon(
            AppIconGlyph.list,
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
              canAddRecommended
                  ? 'Adicione as cláusulas recomendadas para este tipo de '
                        'evento ou edite o contrato para montar a composição '
                        'manualmente. O PDF refletirá exatamente as cláusulas '
                        'persistidas aqui.'
                  : 'Este contrato não possui cláusulas persistidas. O PDF '
                        'não inventa conteúdo: adicione cláusulas para que '
                        'constem no documento.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
                fontSize: 13,
              ),
            ),
          ),
          if (canAddRecommended && onAddRecommendedClauses != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('contract_add_recommended_clauses'),
              onPressed: onAddRecommendedClauses,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              icon: const AppIcon(
                AppIconGlyph.add,
                size: 18,
                color: AppColors.background,
              ),
              label: const Text('ADICIONAR CLÁUSULAS RECOMENDADAS'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClauseReadRow extends StatelessWidget {
  const _ClauseReadRow({required this.clause});

  final ContractClause clause;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '${clause.position}',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontSize: 12,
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
                        style: AppTextStyles.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _ClauseOriginBadge(
                      fromLibrary: clause.isFromLibrary,
                      edited: clause.editedFromLibrary,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  clause.content,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.mutedWhite,
                    fontSize: 13,
                    height: 1.5,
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

class _ClauseOriginBadge extends StatelessWidget {
  const _ClauseOriginBadge({required this.fromLibrary, this.edited = false});

  final bool fromLibrary;
  final bool edited;

  @override
  Widget build(BuildContext context) {
    final label = fromLibrary
        ? (edited ? 'BIBLIOTECA • EDITADA' : 'BIBLIOTECA')
        : 'ESPECÍFICA';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: AppColors.primary,
          fontSize: 8,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
