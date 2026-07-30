import 'package:eventpro/features/assistant/domain/play_quote_summary/play_quote_summary.dart';
import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quotes_play_quote_summary_adapter.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_quote_repository.dart';
import '../quotes_test_helpers.dart';

void main() {
  group('QuotesPlayQuoteSummaryAdapter', () {
    final now = DateTime.utc(2026, 7, 30, 12);
    late FakeQuoteRepository repository;
    late QuotesPlayQuoteSummaryAdapter adapter;

    AssistantCapabilities caps({
      bool plan = true,
      bool execute = true,
    }) =>
        AssistantCapabilities(
          canPlanStructuredQuoteRead: plan,
          canExecuteStructuredQuoteRead: execute,
        );

    setUp(() {
      repository = FakeQuoteRepository();
      adapter = QuotesPlayQuoteSummaryAdapter(
        repository: repository,
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );
    });

    Future<void> seedFull() async {
      await repository.insert(
        sampleQuoteDraft(
          id: 'q-full',
          status: QuoteStatus.sent,
          createdAt: DateTime(2026, 1, 10),
          items: [
            sampleLineItem(name: 'Som completo', quantity: 1),
            sampleLineItem(name: 'Iluminação', quantity: 2),
          ],
        ).copyWith(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Casamento Ana',
            type: 'Casamento',
            date: DateTime(2026, 8, 15),
          ),
          validUntil: DateTime(2026, 7, 31),
          totalCents: 150000,
        ),
      );
    }

    test('found returns allowlisted projection without quote.id', () async {
      await seedFull();
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ORC-2026-0001',
        capabilities: caps(),
      );
      expect(result, isA<PlayQuoteSummaryFound>());
      final projection = (result as PlayQuoteSummaryFound).projection;
      expect(projection.publicNumber, 'ORC-2026-0001');
      expect(projection.clientName, 'Maria Silva');
      expect(projection.eventName, 'Casamento Ana');
      expect(projection.eventType, 'Casamento');
      expect(projection.eventDate, DateTime(2026, 8, 15));
      expect(projection.statusLabelPt, 'Enviado');
      expect(projection.validUntil, DateTime(2026, 7, 31));
      expect(projection.totalCents, 150000);
      expect(projection.items, hasLength(2));
      expect(projection.items.first.name, 'Som completo');
      expect(projection.toString(), isNot(contains('q-full')));
      final encoded = {
        'publicNumber': projection.publicNumber,
        'clientName': projection.clientName,
        'status': projection.statusLabelPt,
      }.toString();
      expect(encoded, isNot(contains('q-full')));
    });

    test('partial omits absent fields', () async {
      await repository.insert(
        sampleQuoteDraft(
          id: 'q-partial',
          createdAt: DateTime(2026, 2, 1),
        ),
      );
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ORC-2026-0001',
        capabilities: caps(),
      );
      final projection = (result as PlayQuoteSummaryFound).projection;
      expect(projection.eventName, isNull);
      expect(projection.eventType, isNull);
      expect(projection.eventDate, isNull);
      expect(projection.validUntil, isNull);
      expect(projection.totalCents, 0);
    });

    test('notFound', () async {
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ORC-2026-9999',
        capabilities: caps(),
      );
      expect(result, isA<PlayQuoteSummaryNotFound>());
      expect(
        (result as PlayQuoteSummaryNotFound).publicNumber,
        'ORC-2026-9999',
      );
    });

    test('invalidNumber', () async {
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ORC-26-1',
        capabilities: caps(),
      );
      expect(result, isA<PlayQuoteSummaryInvalidNumber>());
      expect(repository.listAll(), completion(isEmpty));
    });

    test('dataIntegrityConflict for duplicate numbers', () async {
      repository = FakeQuoteRepository(
        initialQuotes: [
          sampleQuoteDraft(id: 'a').copyWith(number: 'ORC-2026-0001'),
          sampleQuoteDraft(id: 'b').copyWith(number: 'ORC-2026-0001'),
        ],
      );
      adapter = QuotesPlayQuoteSummaryAdapter(
        repository: repository,
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ORC-2026-0001',
        capabilities: caps(),
      );
      expect(result, isA<PlayQuoteSummaryDataIntegrityConflict>());
    });

    test('capability matrix requires plan AND execute', () async {
      await seedFull();
      expect(
        await adapter.lookupByPublicNumber(
          publicNumber: 'ORC-2026-0001',
          capabilities: caps(plan: false, execute: false),
        ),
        isA<PlayQuoteSummaryCapabilityDisabled>(),
      );
      expect(
        await adapter.lookupByPublicNumber(
          publicNumber: 'ORC-2026-0001',
          capabilities: caps(plan: true, execute: false),
        ),
        isA<PlayQuoteSummaryCapabilityDisabled>(),
      );
      expect(
        await adapter.lookupByPublicNumber(
          publicNumber: 'ORC-2026-0001',
          capabilities: caps(plan: false, execute: true),
        ),
        isA<PlayQuoteSummaryCapabilityDisabled>(),
      );
      expect(
        await adapter.lookupByPublicNumber(
          publicNumber: 'ORC-2026-0001',
          capabilities: caps(plan: true, execute: true),
        ),
        isA<PlayQuoteSummaryFound>(),
      );
    });

    test('repository failure yields internalFallback', () async {
      repository.shouldFailOnNextOperation = true;
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ORC-2026-0001',
        capabilities: caps(),
      );
      expect(result, isA<PlayQuoteSummaryInternalFallback>());
    });
  });
}
