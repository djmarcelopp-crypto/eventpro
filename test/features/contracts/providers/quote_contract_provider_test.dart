import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_operation_result.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:eventpro/features/contracts/providers/quote_contract_provider.dart';
import 'package:eventpro/features/contracts/providers/quote_contract_service_provider.dart';
import 'package:eventpro/features/contracts/utils/quote_contract_service.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import '../fakes/contracts_repository_test_overrides.dart';
import '../fakes/fake_contract_clause_library_repository.dart';
import '../fakes/fake_contract_clause_repository.dart';
import '../fakes/fake_contract_repository.dart';
import '../fakes/fake_contract_template_repository.dart';

Quote _buildQuote({String id = 'quote-1'}) {
  final now = DateTime(2026, 7, 13, 10);
  return Quote(
    id: id,
    number: 'ORC-001',
    status: QuoteStatus.approved,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.individual,
      displayName: 'Maria',
      phone: '67999998888',
    ),
    eventSnapshot: const QuoteEventSnapshot(name: 'Evento'),
    items: const [],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: 0,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.approved,
        changedAt: now,
      ),
    ],
    createdAt: now,
    updatedAt: now,
    approvedAt: now,
  );
}

void main() {
  late ProviderContainer container;
  late FakeContractRepository repository;

  QuoteContractService service(ProviderContainer c) =>
      c.read(quoteContractServiceProvider);

  setUp(() async {
    repository = FakeContractRepository();
    container = ProviderContainer(
      overrides: contractsRepositoryOverrides(
        contractRepository: repository,
        templateRepository: FakeContractTemplateRepository(),
        quoteRepository: FakeQuoteRepository(initialQuotes: [_buildQuote()]),
        clauseRepository: FakeContractClauseRepository(),
        clauseLibraryRepository: FakeContractClauseLibraryRepository(),
        clock: () => DateTime(2026, 7, 17, 12),
      ),
    );
    addTearDown(container.dispose);
    await container.read(contractProvider.future);
    container.read(quotesProvider.notifier).hydrate([_buildQuote()]);
  });

  test(
    'generate then remove deletes the contract from the quote list',
    () async {
      final notifier = container.read(
        quoteContractProvider('quote-1').notifier,
      );
      final created = await notifier.generate();
      expect(created.isSuccess, isTrue);
      expect(
        container.read(quoteContractProvider('quote-1')).value,
        hasLength(1),
      );

      final removed = await notifier.remove(created.contract!.id);
      expect(removed.isDeleted, isTrue);
      expect(container.read(quoteContractProvider('quote-1')).value, isEmpty);
    },
  );

  test(
    'remove surfaces contractsProvider invalidation (shared list updated)',
    () async {
      final notifier = container.read(
        quoteContractProvider('quote-1').notifier,
      );
      final created = await notifier.generate();
      await container.read(contractProvider.future);
      expect(container.read(contractProvider).value, hasLength(1));

      await notifier.remove(created.contract!.id);

      await container.read(contractProvider.future);
      expect(container.read(contractProvider).value, isEmpty);
    },
  );

  test(
    'remove rejects protected contracts (sent / signed / expired)',
    () async {
      // Semeamos contratos protegidos diretamente no repositório para evitar
      // o gate de "contrato ativo" no create (sent/signed são ativos).
      final now = DateTime(2026, 7, 17, 12);
      Contract seedContract(String id, String number, ContractStatus status) {
        return Contract(
          id: id,
          quoteId: 'quote-1',
          contractNumber: number,
          status: status,
          notes: '',
          createdAt: now,
          updatedAt: now,
        );
      }

      for (final contract in [
        seedContract('c-sent', 'CTR-2026-0001', ContractStatus.sent),
        seedContract('c-signed', 'CTR-2026-0002', ContractStatus.signed),
        seedContract('c-expired', 'CTR-2026-0003', ContractStatus.expired),
      ]) {
        await repository.insert(contract);
      }
      await container.read(quoteContractProvider('quote-1').future);

      final notifier = container.read(
        quoteContractProvider('quote-1').notifier,
      );

      final sentResult = await notifier.remove('c-sent');
      expect(sentResult.status, ContractOperationStatus.cannotDeleteSent);

      final signedResult = await notifier.remove('c-signed');
      expect(signedResult.status, ContractOperationStatus.cannotDeleteSigned);

      final expiredResult = await notifier.remove('c-expired');
      expect(expiredResult.status, ContractOperationStatus.cannotDeleteExpired);

      // Nenhum item protegido foi removido.
      expect(
        container.read(quoteContractProvider('quote-1')).value,
        hasLength(3),
      );
    },
  );

  test(
    'remove allows deletable statuses (draft / generated / cancelled)',
    () async {
      final notifier = container.read(
        quoteContractProvider('quote-1').notifier,
      );

      // generated (generateForQuote deixa em generated) -> pode excluir
      final generated = await notifier.generate();
      final genResult = await notifier.remove(generated.contract!.id);
      expect(genResult.isDeleted, isTrue);
      expect(container.read(quoteContractProvider('quote-1')).value, isEmpty);

      // cancelled -> pode excluir
      final toCancel = await notifier.generate();
      await service(container).cancelContract(toCancel.contract!.id);
      final cancelResult = await notifier.remove(toCancel.contract!.id);
      expect(cancelResult.isDeleted, isTrue);
      expect(container.read(quoteContractProvider('quote-1')).value, isEmpty);
    },
  );
}
