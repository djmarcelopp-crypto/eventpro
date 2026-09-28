import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';

import '../utils/agenda_event_interval_resolver.dart';
import 'agenda_block.dart';

enum AgendaOccupancyKind { proposal, confirmed, block }

/// Escopo do compromisso na Agenda (PLAY 025):
/// - [AgendaOccupancyScope.commercial] = caráter comercial (casamento, evento,
///   contrato, produção, orçamento) — exibido no modo **OPERAÇÃO** e no **LIFE**.
/// - [AgendaOccupancyScope.personal] = caráter pessoal (buscar filha, médico,
///   academia, família) — exibido **apenas** no modo **LIFE**.
enum AgendaOccupancyScope { commercial, personal }

/// Read-only, computed occupancy entry. Never persisted directly — always
/// derived from a [Quote] (proposal/confirmed) or an [AgendaBlock] (manual
/// block), combined in `agendaOccupancyProvider`.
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
  static AgendaOccupancy? fromQuote(Quote quote) {
    final kind = _kindForStatus(quote.status);
    if (kind == null) {
      return null;
    }

    final interval = AgendaEventIntervalResolver.resolve(quote.eventSnapshot);
    if (interval == null) {
      return null;
    }

    final snapshotName = quote.eventSnapshot.name?.trim();
    final title = (snapshotName == null || snapshotName.isEmpty)
        ? quote.number
        : snapshotName;

    return AgendaOccupancy(
      id: 'quote-${quote.id}',
      kind: kind,
      title: title,
      start: interval.start,
      end: interval.end,
      sourceQuoteId: quote.id,
      venue: _effectiveVenue(quote),
      localAddress: _effectiveAddress(quote),
    );
  }

  static AgendaOccupancy fromBlock(AgendaBlock block) {
    return AgendaOccupancy(
      id: 'block-${block.id}',
      kind: AgendaOccupancyKind.block,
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
