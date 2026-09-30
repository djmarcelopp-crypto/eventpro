import 'package:eventpro/features/quotes/models/quote_event_day_time.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';

import '../models/contract_event_day_time.dart';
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
      dayTimesMode: event.dayTimesMode,
      dayTimes: _freezeDayTimes(event.dayTimes),
      frozenAt: frozenAt,
    );
  }

  /// Cópia PROFUNDA dos horários por dia.
  ///
  /// A fotografia precisa ser imutável de verdade: compartilhar a mesma lista
  /// do orçamento deixaria o contrato mudar junto com ele — exatamente o que
  /// este snapshot existe para impedir. Cada item é recriado como
  /// [ContractEventDayTime], e a lista devolvida não aceita escrita.
  static List<ContractEventDayTime> _freezeDayTimes(
    List<QuoteEventDayTime> dayTimes,
  ) {
    return List.unmodifiable([
      for (final dayTime in dayTimes)
        ContractEventDayTime(
          date: dayTime.date,
          startTime: dayTime.startTime,
          endTime: dayTime.endTime,
        ),
    ]);
  }
}
