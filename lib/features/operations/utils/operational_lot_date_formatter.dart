import 'package:eventpro/core/formatting/brazilian_date_format.dart';

import '../models/operational_lot.dart';

/// Exibição da data do evento no módulo LOTE OPERACIONAL.
///
/// Existe para que a regra de faixa multi-dia não seja reescrita nos cinco
/// pontos que mostram essa data (tela de criação do lote, detalhe, lista e
/// checklist PDF). É o equivalente operacional de `ContractPdfFormatter.dateRange`
/// para o contrato — mesma semântica, vocabulário próprio do lote.
///
/// Deliberadamente separado de [BrazilianDateFormat], que governa o que o
/// usuário **digita** (`DD/MM/AAAA`) e não deve acumular formatos de exibição.
abstract class OperationalLotDateFormatter {
  /// Data do evento do lote como faixa (`07/11/2026 a 08/11/2026`) quando a
  /// data final cai em dia diferente da inicial; caso contrário, a data única de
  /// sempre. `null` quando o lote não tem data do evento.
  static String? eventDateOf(OperationalLot lot) =>
      formatRange(lot.eventDate, lot.eventEndDate);

  /// Mesma faixa, a partir de duas datas soltas — usado na tela de criação do
  /// lote, que lê o orçamento de origem e ainda não tem um [OperationalLot].
  ///
  /// [end] nulo — o estado de todo evento de um dia e de todo registro anterior
  /// à v35 — devolve a data única. A faixa só aparece quando [end] cai em dia
  /// civil **estritamente posterior** a [start]; um fim no mesmo dia ou
  /// anterior (dado inválido, que o formulário bloqueia) também colapsa para a
  /// data única. É a mesma decisão conservadora de
  /// `QuoteEventSnapshot.endCivilDate`, para que lote e orçamento nunca
  /// discordem sobre o mesmo evento.
  ///
  /// As duas datas são convertidas para hora local antes de comparar, porque o
  /// mesmo instante pode cair em dias diferentes conforme o fuso: comparar em
  /// UTC poderia imprimir uma faixa para um evento de um dia.
  static String? formatRange(DateTime? start, DateTime? end) {
    if (start == null) {
      return null;
    }

    final startLocal = start.toLocal();
    final formattedStart = BrazilianDateFormat.format(startLocal);
    if (end == null) {
      return formattedStart;
    }

    final endLocal = end.toLocal();
    final startDay = DateTime(startLocal.year, startLocal.month, startLocal.day);
    final endDay = DateTime(endLocal.year, endLocal.month, endLocal.day);
    if (!endDay.isAfter(startDay)) {
      return formattedStart;
    }

    return '$formattedStart a ${BrazilianDateFormat.format(endLocal)}';
  }
}
