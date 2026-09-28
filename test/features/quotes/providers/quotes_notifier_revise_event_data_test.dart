import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_revision_change.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/providers/quote_clock_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_event_revision_service_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_event_revision_service.dart';

import '../fakes/fake_quote_repository.dart';
import '../fakes/quote_repository_test_overrides.dart';
import '../quotes_test_helpers.dart';
import '../utils/quote_event_revision_fixtures.dart';

/// CP-D2 — o caminho de persistência da revisão dos dados do evento.
///
/// O serviço de domínio (CP-D1) já é testado em isolamento; aqui o alvo é a
/// fronteira: o que o notifier grava, o que ele recusa gravar e o que acontece
/// quando a gravação falha.
void main() {
  group('QuotesNotifier.reviseEventData', () {
    late ProviderContainer container;
    late FakeQuoteRepository repository;
    final fixedNow = DateTime(2026, 9, 22, 23, 0);

    ProviderContainer createContainer() {
      repository = FakeQuoteRepository();
      return ProviderContainer(
        overrides: [
          quoteClockProvider.overrideWithValue(() => fixedNow),
          ...quoteRepositoryOverrides(repository: repository),
          quoteEventRevisionServiceProvider.overrideWithValue(
            QuoteEventRevisionService(
              clock: () => fixedNow,
              idGenerator: sequentialRevisionIds(),
            ),
          ),
        ],
      );
    }

    setUp(() async {
      container = createContainer();
      // `addQuote` sempre cria em rascunho (regra do serviço de rascunho), então
      // um orçamento APROVADO só existe depois de percorrer as transições —
      // exatamente como na aplicação real.
      await container
          .read(quotesProvider.notifier)
          .addQuote(approvedQuote(status: QuoteStatus.draft));
      await container
          .read(quotesProvider.notifier)
          .transitionStatus('quote-rev-1', QuoteStatus.sent);
      await container
          .read(quotesProvider.notifier)
          .transitionStatus('quote-rev-1', QuoteStatus.approved);
    });

    tearDown(() {
      container.dispose();
    });

    Quote currentQuote() =>
        container.read(quotesProvider.notifier).findById('quote-rev-1')!;

    /// Propõe uma correção derivando do atual — exatamente como a tela faz.
    Quote proposedWithHonoree(String honoreeName) {
      final current = currentQuote();
      return current.copyWith(
        eventSnapshot: current.eventSnapshot.copyWith(
          honoreeName: honoreeName,
        ),
      );
    }

    test('grava a correção e mantém approved, approvedAt e revision', () async {
      final before = currentQuote();

      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposedWithHonoree('Ana Beatriz'));

      expect(result.status, QuoteEventRevisionStatus.success);

      final after = currentQuote();
      expect(after.eventSnapshot.honoreeName, 'Ana Beatriz');
      expect(after.status, QuoteStatus.approved);
      expect(after.approvedAt, before.approvedAt);
      expect(after.revision, before.revision);
      expect(after.paymentTerms, before.paymentTerms);
      expect(after.items, before.items);
      expect(after.totalCents, before.totalCents);
    });

    test('a correção também é persistida no repositório', () async {
      await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposedWithHonoree('Ana Beatriz'));

      final persisted = await repository.findById('quote-rev-1');
      expect(persisted!.eventSnapshot.honoreeName, 'Ana Beatriz');
      expect(persisted.revisionChanges, hasLength(1));
      expect(
        persisted.revisionChanges.single.kind,
        QuoteRevisionChangeKind.eventDataChanged,
      );
    });

    test('registra eventDataChanged com before e after', () async {
      await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposedWithHonoree('Ana Beatriz'));

      final change = currentQuote().revisionChanges.single;
      expect(change.kind, QuoteRevisionChangeKind.eventDataChanged);
      expect(change.fieldName, 'honoreeName');
      expect(change.beforeValue, 'Ana');
      expect(change.afterValue, 'Ana Beatriz');
      expect(change.changedAt, fixedNow);
    });

    test('alteração comercial é recusada e nada é gravado', () async {
      final before = currentQuote();
      final proposed = before.copyWith(discountCents: 99_999);

      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposed);

      expect(result.status, QuoteEventRevisionStatus.blocked);

      final after = currentQuote();
      expect(after.discountCents, before.discountCents);
      expect(after.revisionChanges, isEmpty);
      final persisted = await repository.findById('quote-rev-1');
      expect(persisted!.discountCents, before.discountCents);
    });

    test('alteração de data é recusada mesmo junto de campo válido', () async {
      final before = currentQuote();
      final proposed = before.copyWith(
        eventSnapshot: before.eventSnapshot.copyWith(
          date: DateTime(2026, 12, 31),
          honoreeName: 'Beatriz',
        ),
      );

      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposed);

      expect(result.status, QuoteEventRevisionStatus.blocked);
      expect(currentQuote().eventSnapshot.honoreeName, 'Ana');
      expect(currentQuote().revisionChanges, isEmpty);
    });

    test('sem alterações não grava nada', () async {
      final current = currentQuote();

      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(current);

      expect(result.status, QuoteEventRevisionStatus.noChanges);
      expect(currentQuote().revisionChanges, isEmpty);
    });

    test('orçamento não aprovado é recusado', () async {
      final draft = sampleQuoteDraft(
        id: 'quote-draft',
        status: QuoteStatus.sent,
      );
      await container.read(quotesProvider.notifier).addQuote(draft);
      final stored = container
          .read(quotesProvider.notifier)
          .findById('quote-draft')!;

      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(
            stored.copyWith(
              eventSnapshot: stored.eventSnapshot.copyWith(honoreeName: 'X'),
            ),
          );

      expect(result.status, QuoteEventRevisionStatus.notApproved);
    });

    test('falha de gravação não altera o estado em memória', () async {
      final before = currentQuote();
      repository.shouldFailOnNextOperation = true;

      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposedWithHonoree('Ana Beatriz'));

      expect(result.status, QuoteEventRevisionStatus.persistenceFailed);
      expect(result.errorMessage, isNotNull);

      // O estado só é trocado depois da gravação bem-sucedida.
      final after = currentQuote();
      expect(after.eventSnapshot.honoreeName, before.eventSnapshot.honoreeName);
      expect(after.revisionChanges, isEmpty);
    });

    test('orçamento inexistente é recusado', () async {
      final result = await container
          .read(quotesProvider.notifier)
          .reviseEventData(
            approvedQuote(id: 'quote-inexistente'),
          );

      expect(result.status, QuoteEventRevisionStatus.notApproved);
    });

    test('não apaga nenhum dado do orçamento ao salvar a correção', () async {
      final before = currentQuote();

      await container
          .read(quotesProvider.notifier)
          .reviseEventData(proposedWithHonoree('Ana Beatriz'));

      final after = currentQuote();
      expect(after.id, before.id);
      expect(after.number, before.number);
      expect(after.clientSnapshot.displayName, before.clientSnapshot.displayName);
      expect(after.companySnapshot, before.companySnapshot);
      expect(after.validUntil, before.validUntil);
      expect(after.notes, before.notes);
      expect(after.internalNotes, before.internalNotes);
      expect(after.createdAt, before.createdAt);
      expect(after.statusHistory, before.statusHistory);
      // Demais campos do evento intactos.
      expect(after.eventSnapshot.name, before.eventSnapshot.name);
      expect(after.eventSnapshot.type, before.eventSnapshot.type);
      expect(after.eventSnapshot.date, before.eventSnapshot.date);
      expect(after.eventSnapshot.startTime, before.eventSnapshot.startTime);
      expect(after.eventSnapshot.endTime, before.eventSnapshot.endTime);
      expect(after.eventSnapshot.venueName, before.eventSnapshot.venueName);
      expect(
        after.eventSnapshot.addressSummary,
        before.eventSnapshot.addressSummary,
      );
      expect(after.eventSnapshot.guestCount, before.eventSnapshot.guestCount);
    });
  });
}
