import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';

import '../models/contract_event_snapshot.dart';

/// Congela os dados do evento de um orçamento na fotografia do contrato.
///
/// Ponto único onde vive a regra de **quais campos são congelados**. O escopo é
/// deliberadamente restrito aos dados do evento: itens, valores e demais
/// informações comerciais continuam vindo do orçamento e não passam por aqui.
///
/// O resultado é uma CÓPIA. Depois de criada, a fotografia não acompanha o
/// orçamento — corrigir o evento no orçamento não altera contratos já criados.
class ContractEventSnapshotFreezer {
  const ContractEventSnapshotFreezer();

  ContractEventSnapshot freeze({
    required String contractId,
    required QuoteEventSnapshot event,
    required DateTime frozenAt,
  }) {
    return ContractEventSnapshot(
      contractId: contractId,
      name: event.name,
      type: event.type,
      date: event.date,
      endDate: event.endDate,
      startTime: event.startTime,
      endTime: event.endTime,
      venueName: event.venueName,
      addressSummary: event.addressSummary,
      guestCount: event.guestCount,
      honoreeName: event.honoreeName,
      frozenAt: frozenAt,
    );
  }
}
