import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/module_reader/module_reader.dart';
import '../../quotes/models/quote.dart';
import '../models/contract.dart';
import '../models/contract_status.dart';
import '../utils/contract_quote_presenter.dart';

/// PAISAGEM — ficha ampliada do contrato.
///
/// Reúne o fluxo de assinatura (gerado, enviado, assinado, validade) e os dados
/// do orçamento de origem. Tudo vem do contrato e do orçamento reais; nada é
/// estimado.
class ContractReaderPanel extends StatelessWidget {
  const ContractReaderPanel({
    super.key,
    required this.contract,
    required this.quote,
    required this.onOpenDetail,
  });

  final Contract contract;
  final Quote? quote;
  final VoidCallback onOpenDetail;

  static Color _statusColor(ContractStatus status) => switch (status) {
    ContractStatus.signed => AppColors.success,
    ContractStatus.sent || ContractStatus.generated => AppColors.primary,
    ContractStatus.cancelled || ContractStatus.expired => AppColors.error,
    ContractStatus.draft => AppColors.secondaryText,
  };

  static String? _date(DateTime? value) {
    if (value == null) {
      return null;
    }
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }

  @override
  Widget build(BuildContext context) {
    final clientName = ContractQuotePresenter.clientName(quote);
    final eventName = ContractQuotePresenter.eventName(quote);
    final notes = contract.notes.trim();

    final flow = <Widget>[];
    void addFlow(String label, DateTime? value) {
      final formatted = _date(value);
      if (formatted != null) {
        flow.add(ModuleReaderRow(label: label, value: formatted));
      }
    }

    addFlow('Gerado em', contract.generatedAt);
    addFlow('Enviado em', contract.sentAt);
    addFlow('Assinado em', contract.signedAt);
    addFlow('Expira em', contract.expiresAt);
    if (flow.isEmpty) {
      flow.add(
        ModuleReaderRow(
          label: 'Fluxo',
          value: 'Nenhuma etapa registrada até agora',
        ),
      );
    }

    return ModuleReaderPanel(
      eyebrow: 'Contrato ${contract.contractNumber}',
      title: clientName,
      subtitle: eventName,
      badge: ModuleReaderBadge(
        label: contract.status.label,
        color: _statusColor(contract.status),
      ),
      sections: [
        ModuleReaderSection(
          title: 'Valores e origem',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ModuleReaderStatGrid(
                stats: [
                  ModuleReaderStat(
                    label: 'Valor',
                    value: ContractQuotePresenter.value(quote),
                    emphasis: true,
                  ),
                  ModuleReaderStat(
                    label: 'Orçamento',
                    value: ContractQuotePresenter.originNumber(quote) ?? '—',
                  ),
                  ModuleReaderStat(
                    label: 'Etapa',
                    value: contract.status.label,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ModuleReaderRow(
                label: 'Evento',
                value: eventName,
              ),
              ModuleReaderRow(
                label: 'Data do evento',
                value: ContractQuotePresenter.eventDate(quote),
              ),
              ModuleReaderRow(
                label: 'Local',
                value: ContractQuotePresenter.eventLocal(quote),
              ),
            ],
          ),
        ),
        ModuleReaderSection(
          title: 'Fluxo de assinatura',
          child: Column(children: flow),
        ),
        ModuleReaderSection(
          title: 'Registro',
          child: Column(
            children: [
              ModuleReaderRow(
                label: 'Criado em',
                value: _date(contract.createdAt) ?? '—',
              ),
              ModuleReaderRow(
                label: 'Atualizado em',
                value: _date(contract.updatedAt) ?? '—',
              ),
              ModuleReaderRow(
                label: 'Modelo',
                value: contract.templateId?.trim().isNotEmpty == true
                    ? contract.templateId!.trim()
                    : 'Modelo padrão',
              ),
            ],
          ),
        ),
        if (notes.isNotEmpty)
          ModuleReaderSection(
            title: 'Observações',
            child: Text(
              notes,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.mutedWhite,
                height: 1.5,
              ),
            ),
          ),
      ],
      actions: [
        ModuleReaderAction(
          label: 'Abrir contrato',
          icon: Icons.open_in_new_rounded,
          primary: true,
          onPressed: onOpenDetail,
        ),
      ],
    );
  }
}
