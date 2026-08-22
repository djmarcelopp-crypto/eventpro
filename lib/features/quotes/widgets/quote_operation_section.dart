import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/primary_button.dart';
import '../../operations/providers/operational_lot_service_provider.dart';
import '../models/quote.dart';
import '../models/quote_status.dart';
import 'quote_detail_section.dart';

/// FASE 5 — nova porta de entrada da operação do evento no orçamento aprovado.
///
/// A ação só aparece quando [Quote.status] == `approved` (respeitando o status
/// real, sem regra nova). O clique consulta o lote existente via
/// `listByQuoteId`:
///
/// - lote já existe → abre direto `/operations/lots/:id`;
/// - lote não existe → abre `/operations/lots/new` com o `quoteId` informado.
///
/// Nenhuma regra de domínio aqui — o `OperationalLotService` continua sendo a
/// autoridade de elegibilidade e duplicidade.
class QuoteOperationSection extends ConsumerWidget {
  const QuoteOperationSection({super.key, required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (quote.status != QuoteStatus.approved) {
      return const SizedBox.shrink();
    }
    return QuoteDetailSection(
      key: const Key('quote_operation_section'),
      title: 'Operação do evento',
      items: const [],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Prepare, confira e acompanhe a execução deste evento.',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            key: const Key('quote_operation_open_button'),
            label: 'Iniciar operação',
            onPressed: () => _openOperation(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _openOperation(BuildContext context, WidgetRef ref) async {
    final lots = await ref
        .read(operationalLotServiceProvider)
        .listByQuoteId(quote.id);
    if (!context.mounted) {
      return;
    }
    if (lots.isEmpty) {
      context.push(AppRoutes.operationsLotNewWithQuote(quote.id));
    } else {
      context.push(AppRoutes.operationsLotDetail(lots.first.id));
    }
  }
}
