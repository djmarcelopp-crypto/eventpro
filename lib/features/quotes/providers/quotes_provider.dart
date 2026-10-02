import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/quote_deletion_result.dart';
import '../data/repositories/quote_repository.dart';
import '../models/quote.dart';
import '../models/quote_status.dart';
import '../models/quote_status_history_entry.dart';
import '../utils/quote_calculator.dart';
import '../utils/quote_draft_creation_service.dart';
import '../utils/quote_event_revision_service.dart';
import '../utils/quote_status_transitions.dart';
import 'quote_clock_provider.dart';
import 'quote_event_revision_service_provider.dart';
import 'quote_repository_provider.dart';

class QuotesNotifier extends Notifier<List<Quote>> {
  QuoteRepository get _repository => ref.read(quoteRepositoryProvider);

  QuoteDraftCreationService get _draftCreation =>
      QuoteDraftCreationService(_repository, clock: _now);

  QuoteEventRevisionService get _revisionService =>
      ref.read(quoteEventRevisionServiceProvider);

  @override
  List<Quote> build() => [];

  void hydrate(List<Quote> quotes) {
    state = quotes;
  }

  DateTime _now() => ref.read(quoteClockProvider)();

  Future<bool> addQuote(Quote draft) async {
    final outcome = await _draftCreation.createDraft(draft);
    if (!outcome.success || outcome.quote == null) {
      return false;
    }
    if (!outcome.idempotentReplay) {
      state = [...state, outcome.quote!];
    } else if (findById(outcome.quote!.id) == null) {
      state = [...state, outcome.quote!];
    }
    return true;
  }

  Quote? findById(String id) {
    for (final quote in state) {
      if (quote.id == id) {
        return quote;
      }
    }
    return null;
  }

  Future<bool> updateQuote(Quote quote) async {
    final existing = findById(quote.id);
    if (existing == null || existing.status != QuoteStatus.draft) {
      return false;
    }

    final items = [
      for (final item in quote.items)
        QuoteCalculator.withCalculatedLineTotal(item),
    ];
    final subtotalCents = QuoteCalculator.subtotalCents(items);
    final totalCents = QuoteCalculator.totalCents(
      subtotalCents: subtotalCents,
      discountCents: quote.discountCents,
      freightCents: quote.freightCents,
    );

    final updated = Quote(
      id: existing.id,
      number: existing.number,
      status: existing.status,
      clientSnapshot: quote.clientSnapshot,
      eventSnapshot: quote.eventSnapshot,
      items: items,
      subtotalCents: subtotalCents,
      discountCents: quote.discountCents,
      freightCents: quote.freightCents,
      totalCents: totalCents,
      statusHistory: existing.statusHistory,
      validUntil: quote.validUntil,
      notes: quote.notes,
      internalNotes: quote.internalNotes,
      // Sem repassar as garantias, salvar a edição de um rascunho apagava o
      // que o usuário digitou no campo "Garantias" (v34).
      guarantees: quote.guarantees,
      companySnapshot: existing.companySnapshot,
      createdAt: existing.createdAt,
      updatedAt: _now(),
      approvedAt: existing.approvedAt,
    );

    try {
      await _repository.update(updated);
      state = [
        for (final current in state)
          if (current.id == updated.id) updated else current,
      ];
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Aplica uma revisão pós-aprovação dos DADOS DO EVENTO.
  ///
  /// [proposed] deve ser derivado de `current.copyWith(eventSnapshot: ...)` —
  /// nunca reconstruído a partir do formulário. Ver
  /// [QuoteEventRevisionService], que recusa qualquer alteração fora da
  /// allowlist de campos cadastrais do evento.
  ///
  /// Nada é persistido a menos que a revisão seja integralmente válida: os
  /// bloqueios (data/horário, dados comerciais) são decididos no domínio, antes
  /// de qualquer escrita.
  Future<QuoteEventRevisionResult> reviseEventData(Quote proposed) async {
    final existing = findById(proposed.id);
    if (existing == null) {
      return QuoteEventRevisionResult.notApproved();
    }

    final result = _revisionService.revise(
      current: existing,
      proposed: proposed,
    );

    if (!result.isSuccess) {
      return result;
    }

    final revised = result.quote!;
    try {
      await _repository.update(revised);
    } catch (_) {
      // O orçamento permanece exatamente como estava: nada foi aplicado em
      // memória porque o estado só é trocado depois da gravação bem-sucedida.
      return QuoteEventRevisionResult.persistenceFailed();
    }

    state = [
      for (final current in state)
        if (current.id == revised.id) revised else current,
    ];
    return result;
  }

  Future<bool> transitionStatus(String id, QuoteStatus target) async {
    final existing = findById(id);
    if (existing == null) {
      return false;
    }

    if (!QuoteStatusTransitions.isAllowed(existing.status, target)) {
      return false;
    }

    final now = _now();
    final historyEntry = QuoteStatusHistoryEntry(
      previousStatus: existing.status,
      newStatus: target,
      changedAt: now,
    );

    final reopeningForEditing =
        existing.status == QuoteStatus.approved && target == QuoteStatus.draft;

    final updated = existing.copyWith(
      status: target,
      updatedAt: now,
      approvedAt: target == QuoteStatus.approved ? now : null,
      clearApprovedAt: reopeningForEditing,
      statusHistory: [...existing.statusHistory, historyEntry],
    );

    try {
      await _repository.update(updated);
      state = [
        for (final current in state)
          if (current.id == updated.id) updated else current,
      ];
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Physically deletes the quote when no business dependency blocks it.
  /// On success the quote leaves the in-memory list.
  Future<QuoteDeletionResult> deleteQuote(String id) async {
    final result = await _repository.delete(id);
    if (result.isDeleted) {
      state = [
        for (final current in state)
          if (current.id != id) current,
      ];
    }
    return result;
  }
}

final quotesProvider = NotifierProvider<QuotesNotifier, List<Quote>>(
  QuotesNotifier.new,
);
