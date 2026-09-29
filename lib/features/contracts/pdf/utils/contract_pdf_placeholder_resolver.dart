import '../models/contract_pdf_ready_data.dart';
import 'contract_pdf_formatter.dart';

/// Resolve os placeholders parametrizáveis das cláusulas do contrato.
///
/// Placeholders suportados (os mesmos usados no seed da biblioteca):
/// `{{cliente}}`, `{{contratada}}`, `{{evento}}`, `{{data_evento}}`,
/// `{{local_evento}}`, `{{valor_total}}`, `{{numero_contrato}}`,
/// `{{numero_orcamento}}`, `{{forma_pagamento}}` e `{{aniversariante}}`.
///
/// O `{{aniversariante}}` é **aditivo**: só resolve quando a cláusula o usa
/// explicitamente, e seu valor vem de [ContractPdfEventData.honoreeName] —
/// ou seja, do `ContractEventSnapshot` congelado, nunca do orçamento vivo.
///
/// Dados indisponíveis são substituídos por texto vazio e o espaço residual é
/// normalizado — nenhum placeholder fica visível no PDF final. Nenhum dado
/// fictício é inserido: o resolver usa exclusivamente o [ContractPdfReadyData]
/// construído a partir do contrato e de seus snapshots reais.
class ContractPdfPlaceholderResolver {
  const ContractPdfPlaceholderResolver({required this.data});

  final ContractPdfReadyData data;

  /// Padrão de qualquer placeholder restante (ex.: variável desconhecida).
  static final RegExp leftoverPlaceholderPattern = RegExp(r'\{\{[a-z_]*\}\}');

  String resolve(String text) {
    var resolved = text
        .replaceAll('{{cliente}}', data.client.displayName)
        .replaceAll('{{contratada}}', data.company.displayName)
        .replaceAll('{{evento}}', data.event.name ?? '')
        .replaceAll('{{aniversariante}}', data.event.honoreeName ?? '')
        .replaceAll(
          '{{data_evento}}',
          // Faixa quando o evento congelado atravessa mais de um dia: a data
          // dentro do corpo das cláusulas precisa contar a mesma história que o
          // cabeçalho "DATA" do documento.
          ContractPdfFormatter.dateRange(data.event.date, data.event.endDate),
        )
        .replaceAll('{{local_evento}}', _eventLocal())
        .replaceAll(
          '{{valor_total}}',
          ContractPdfFormatter.money(data.totalCents),
        )
        .replaceAll('{{numero_contrato}}', data.contractNumber)
        .replaceAll('{{numero_orcamento}}', data.originQuoteNumber ?? '')
        .replaceAll('{{forma_pagamento}}', data.paymentTerms ?? '');

    // Nunca deixar sintaxe de template visível no documento final.
    resolved = resolved.replaceAll(leftoverPlaceholderPattern, '');
    // Normaliza espaços residuais criados por substituições vazias.
    resolved = resolved
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAllMapped(RegExp(r'\s+([.,;:!?])'), (match) => match.group(1)!)
        .trim();
    return resolved;
  }

  String _eventLocal() {
    final parts = <String>[
      if (data.event.venueName != null && data.event.venueName!.isNotEmpty)
        data.event.venueName!,
      if (data.event.addressSummary != null &&
          data.event.addressSummary!.isNotEmpty)
        data.event.addressSummary!,
    ];
    return parts.join(' • ');
  }
}
