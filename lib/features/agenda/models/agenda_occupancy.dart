import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_date_formatter.dart';

import '../utils/agenda_event_interval_resolver.dart';
import 'agenda_block.dart';

enum AgendaOccupancyKind { proposal, confirmed, event, block }

/// Escopo do compromisso na Agenda (PLAY 025):
/// - [AgendaOccupancyScope.commercial] = caráter comercial (casamento, evento,
///   contrato, produção, orçamento) — exibido no modo **OPERAÇÃO** e no **LIFE**.
/// - [AgendaOccupancyScope.personal] = caráter pessoal (buscar filha, médico,
///   academia, família) — exibido **apenas** no modo **LIFE**.
enum AgendaOccupancyScope { commercial, personal }

/// Read-only, computed occupancy entry. Never persisted directly — always
/// derived from a [Quote] (proposal/confirmed) or an [AgendaBlock] (real
/// independent event or manual availability block), combined in
/// `agendaOccupancyProvider`.
class AgendaOccupancy {
  const AgendaOccupancy({
    required this.id,
    required this.kind,
    required this.title,
    required this.start,
    required this.end,
    this.sourceQuoteId,
    this.sourceBlockId,
    this.venue,
    this.localAddress,
    // PLAY AJUSTE FINAL — anotação complementar discreta (obs. do compromisso).
    // Additive — null quando não há informação complementar.
    this.notes,
    // PLAY 025: additive — defaults to commercial so existing data keeps its
    // current behavior (shown in both MODE). Manual blocks created via the
    // official form are commercial (business booking).
    this.scope = AgendaOccupancyScope.commercial,
  });

  final String id;
  final AgendaOccupancyKind kind;
  final String title;
  final DateTime start;
  final DateTime end;
  final String? sourceQuoteId;
  final String? sourceBlockId;

  /// Venue / client label shown as the card's "local" secondary line
  /// (PLAY 021). Additive — null when unknown.
  final String? venue;

  /// Address summary shown with the venue on the card's secondary line. Also
  /// additive — null when unknown.
  final String? localAddress;

  /// PLAY AJUSTE FINAL — pequena anotação complementar (ex.: "Montagem 07:00 •
  /// Painel P5"), exibida em fonte menor/cinza no card. Additive — null quando
  /// não há informação complementar, para não criar linha vazia.
  final String? notes;

  /// PLAY 025 — escopo do compromisso (comercial x pessoal). Usado pelo
  /// filtro global de modo (OPERAÇÃO x LIFE) sobre uma ÚNICA coleção.
  final AgendaOccupancyScope scope;

  /// Returns `null` when the quote's status is ignored for agenda purposes
  /// (rejected/cancelled) or when the event snapshot has no date.
  ///
  /// Atalho para quem só precisa de UMA ocupação — eventos de um dia, e o
  /// evento contínuo (que é uma ocupação por definição). Para um evento por dia
  /// esta função devolve apenas o primeiro dia; quem exibe a agenda usa
  /// [fromQuoteAll].
  static AgendaOccupancy? fromQuote(Quote quote) {
    final all = fromQuoteAll(quote);
    return all.isEmpty ? null : all.first;
  }

  /// Todas as ocupações que o orçamento gera, em ordem cronológica.
  ///
  /// * evento de um dia, ou multi-dia **contínuo** -> UMA ocupação que cobre a
  ///   faixa inteira. É o caso do casamento que atravessa a meia-noite e o
  ///   estado de todo registro anterior à v36 — o visual não muda;
  /// * evento **por dia** -> uma ocupação por dia, cada uma no horário real
  ///   daquele dia. É o que faz a agenda refletir a programação de um
  ///   congresso, em vez de mostrar um bloco único de ponta a ponta.
  ///
  /// Vazia quando o status é ignorado (rejeitado/cancelado) ou quando o evento
  /// não tem data.
  static List<AgendaOccupancy> fromQuoteAll(Quote quote) {
    final kind = _kindForStatus(quote.status);
    if (kind == null) {
      return const [];
    }

    final intervals = AgendaEventIntervalResolver.resolveAll(
      quote.eventSnapshot,
    );
    if (intervals.isEmpty) {
      return const [];
    }

    final snapshotName = quote.eventSnapshot.name?.trim();
    final title = (snapshotName == null || snapshotName.isEmpty)
        ? quote.number
        : snapshotName;
    final venue = _effectiveVenue(quote);
    final address = _effectiveAddress(quote);

    return List.unmodifiable([
      for (final interval in intervals)
        AgendaOccupancy(
          // O id precisa ser ÚNICO por ocupação: um evento por dia gera várias,
          // e repetir `quote-<id>` faria a lista tratar dias distintos como a
          // mesma entrada. O dia entra como sufixo só quando já há mais de uma;
          // com uma única ocupação o id permanece EXATAMENTE o de antes da v36.
          id: intervals.length == 1
              ? 'quote-${quote.id}'
              : 'quote-${quote.id}#${QuoteDateFormatter.dayKey(interval.start)}',
          kind: kind,
          title: title,
          start: interval.start,
          end: interval.end,
          sourceQuoteId: quote.id,
          venue: venue,
          localAddress: address,
        ),
    ]);
  }

  static AgendaOccupancy fromBlock(AgendaBlock block) {
    return AgendaOccupancy(
      id: 'block-${block.id}',
      // A natureza vem do REGISTRO, nunca do título ou da ausência de
      // orçamento: um evento real independente aparece como evento (azul), e um
      // bloqueio de disponibilidade continua como bloqueio (cinza).
      kind: block.isEvent
          ? AgendaOccupancyKind.event
          : AgendaOccupancyKind.block,
      title: block.title,
      start: block.start,
      end: block.end,
      sourceBlockId: block.id,
      // PLAY AJUSTE FINAL — a anotação (Observações do bloqueio) viaja com a
      // ocupação para ser exibida no card como linha secundária discreta.
      notes: block.notes?.trim(),
      // Escopo definido na criação (OPERAÇÃO x LIFE); default commercial.
      scope: block.scope,
    );
  }

  static AgendaOccupancyKind? _kindForStatus(QuoteStatus status) {
    switch (status) {
      case QuoteStatus.draft:
      case QuoteStatus.sent:
        return AgendaOccupancyKind.proposal;
      case QuoteStatus.approved:
        return AgendaOccupancyKind.confirmed;
      case QuoteStatus.rejected:
      case QuoteStatus.cancelled:
        return null;
    }
  }

  static String? _effectiveVenue(Quote quote) {
    final eventVenue = quote.eventSnapshot.venueName?.trim();
    if (eventVenue != null && eventVenue.isNotEmpty) {
      return eventVenue;
    }
    final clientName = quote.clientSnapshot.displayName.trim();
    return clientName.isEmpty ? null : clientName;
  }

  static String? _effectiveAddress(Quote quote) {
    final eventAddress = quote.eventSnapshot.addressSummary?.trim();
    if (eventAddress != null && eventAddress.isNotEmpty) {
      return eventAddress;
    }
    final clientAddress = quote.clientSnapshot.addressSummary?.trim();
    return clientAddress == null || clientAddress.isEmpty
        ? null
        : clientAddress;
  }
}
