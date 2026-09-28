import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/feedback/app_status_banner.dart';

/// Faixa de contexto do MODO REVISÃO.
///
/// Existe para que o usuário saiba, antes de mexer em qualquer campo, que o
/// orçamento está aprovado e que a edição é restrita. Sem isso, um formulário
/// com metade dos campos desabilitados parece um bug.
class QuoteEventRevisionBanner extends StatelessWidget {
  const QuoteEventRevisionBanner({super.key});

  static const title = 'APROVADO — MODO REVISÃO';
  static const explanation =
      'A aprovação comercial continua válida. Somente os dados cadastrais do '
      'evento podem ser corrigidos; itens, valores, desconto, frete, condições '
      'de pagamento e observações permanecem bloqueados. Data e horário '
      'também não são alteráveis aqui.';

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('quote_revision_banner'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.success.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.lock_open_outlined,
                    color: AppColors.success,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(explanation, style: AppTextStyles.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}

/// Aviso de que os dados comerciais estão congelados nesta edição.
///
/// No modo revisão os blocos comerciais (cliente, itens, desconto, frete,
/// validade e observações) NÃO são renderizados como campos editáveis. Em vez
/// de desabilitar cada campo — o que deixaria a porta aberta para um widget
/// esquecido emitir uma alteração — eles são substituídos por este aviso, que
/// nomeia exatamente o que está bloqueado.
class QuoteEventRevisionLockedCommercialNotice extends StatelessWidget {
  const QuoteEventRevisionLockedCommercialNotice({super.key});

  static const lockedFields = <String>[
    'Cliente',
    'Itens e serviços',
    'Quantidades',
    'Valores',
    'Desconto',
    'Frete',
    'Condições de pagamento',
    'Validade da proposta',
    'Observações',
  ];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const Key('quote_revision_locked_commercial_notice'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Dados comerciais bloqueados',
                  style: AppTextStyles.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Estes dados foram aprovados pelo cliente e não mudam por aqui. '
            'Para alterá-los, use o fluxo comercial apropriado.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final field in lockedFields) _LockedFieldChip(label: field),
            ],
          ),
        ],
      ),
    );
  }
}

class _LockedFieldChip extends StatelessWidget {
  const _LockedFieldChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.lock_outline,
            size: 12,
            color: AppColors.secondaryText,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

/// Aviso neutro de que a revisão não produziu alteração.
///
/// Não é erro: nada estava diferente, então nada foi registrado. Por isso usa
/// tom informativo em vez do vermelho de [_saveError].
class QuoteEventRevisionNoChangesNotice extends StatelessWidget {
  const QuoteEventRevisionNoChangesNotice({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppStatusBanner(
      key: const Key('quote_revision_no_changes_notice'),
      message: message,
      tone: AppStatusBannerTone.info,
    );
  }
}
