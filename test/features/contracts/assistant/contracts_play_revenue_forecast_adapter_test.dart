import 'package:eventpro/features/assistant/domain/play_revenue_forecast/play_revenue_forecast.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/contracts/assistant/contracts_play_revenue_forecast_adapter.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/utils/contract_query_service.dart';
import 'package:eventpro/features/contracts/utils/contract_revenue_forecast_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_repository.dart';
import '../../quotes/quotes_test_helpers.dart';
import '../fakes/fake_contract_event_snapshot_repository.dart';
import '../fakes/fake_contract_repository.dart';

/// Read-only repository that always fails: proves a read failure is admitted.
class _BrokenContractRepository implements ContractRepository {
  @override
  Future<List<Contract>> listAll() async => throw StateError('ERP indisponível');

  @override
  Future<Contract?> findById(String id) async => throw StateError('ERP');

  @override
  Future<List<Contract>> listByQuoteId(String quoteId) async =>
      throw StateError('ERP');

  @override
  Future<void> insert(Contract contract) async => throw UnimplementedError();

  @override
  Future<void> update(Contract contract) async => throw UnimplementedError();

  @override
  Future<void> delete(String id) async => throw UnimplementedError();
}

Contract _contract({
  required String id,
  required String quoteId,
  ContractStatus status = ContractStatus.signed,
}) {
  return Contract(
    id: id,
    quoteId: quoteId,
    contractNumber: 'CTR-2026-0001',
    status: status,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

ContractEventSnapshot _snapshot(String contractId, DateTime date) {
  return ContractEventSnapshot(
    contractId: contractId,
    date: date,
    frozenAt: DateTime(2026, 1, 1),
  );
}

void main() {
  final caps = AssistantCapabilities.localPlayUi();

  ({
    ContractsPlayRevenueForecastAdapter adapter,
    FakeContractRepository contracts,
  })
  adapterWith({
    List<Contract> contracts = const [],
    List<ContractEventSnapshot> snapshots = const [],
    Map<String, int> quoteTotals = const {},
  }) {
    final contractRepository = FakeContractRepository(
      initialContracts: contracts,
    );
    final service = ContractRevenueForecastService(
      contractQueryService: ContractQueryService(contractRepository),
      snapshotRepository: FakeContractEventSnapshotRepository(
        initialSnapshots: snapshots,
      ),
      quoteRepository: FakeQuoteRepository(
        initialQuotes: [
          for (final entry in quoteTotals.entries)
            sampleQuoteDraft(id: entry.key).copyWith(totalCents: entry.value),
        ],
      ),
    );
    return (
      adapter: ContractsPlayRevenueForecastAdapter(service),
      contracts: contractRepository,
    );
  }

  Future<PlayRevenueForecastResult> lookup(
    ContractsPlayRevenueForecastAdapter adapter, {
    AssistantCapabilities? capabilities,
  }) {
    return adapter.forecastSignedContracts(
      periodFrom: DateTime(2026, 11, 1),
      periodTo: DateTime(2026, 11, 30),
      capabilities: capabilities ?? caps,
    );
  }

  group('CP-6 ContractsPlayRevenueForecastAdapter', () {
    test('1. encontrado devolve a projeção com a soma', () async {
      final harness = adapterWith(
        contracts: [_contract(id: 'c1', quoteId: 'q1')],
        snapshots: [_snapshot('c1', DateTime(2026, 11, 9))],
        quoteTotals: {'q1': 350000},
      );

      final result = await lookup(harness.adapter);

      expect(result, isA<PlayRevenueForecastFound>());
      final projection = (result as PlayRevenueForecastFound).projection;
      expect(projection.totalCents, 350000);
      expect(projection.signedContractCount, 1);
      expect(projection.periodFrom, DateTime(2026, 11, 1));
      expect(projection.periodTo, DateTime(2026, 11, 30));
    });

    test('2. sem contrato assinado é vazio — um zero real', () async {
      final harness = adapterWith(
        contracts: [
          _contract(id: 'c1', quoteId: 'q1', status: ContractStatus.sent),
        ],
      );

      final result = await lookup(harness.adapter);

      expect(result, isA<PlayRevenueForecastEmpty>());
    });

    test('3. capability desabilitada não toca no ERP', () async {
      final harness = adapterWith(
        contracts: [_contract(id: 'c1', quoteId: 'q1')],
      );
      harness.contracts.shouldFailOnNextOperation = true;

      final result = await lookup(
        harness.adapter,
        capabilities: caps.copyWith(canExecuteStructuredContractRead: false),
      );

      expect(result, isA<PlayRevenueForecastCapabilityDisabled>());
      // A flag continua armada: nenhuma escrita foi tentada.
      expect(harness.contracts.shouldFailOnNextOperation, isTrue);
    });

    test('4. período invertido é recusado', () async {
      final harness = adapterWith();

      final result = await harness.adapter.forecastSignedContracts(
        periodFrom: DateTime(2026, 11, 30),
        periodTo: DateTime(2026, 11, 1),
        capabilities: caps,
      );

      expect(result, isA<PlayRevenueForecastInvalidPeriod>());
    });

    test('5. nada somável com contrato do período sem valor NÃO vira zero',
        () async {
      final harness = adapterWith(
        contracts: [_contract(id: 'c1', quoteId: 'q-missing')],
        snapshots: [_snapshot('c1', DateTime(2026, 11, 9))],
      );

      final result = await lookup(harness.adapter);

      // A leitura funcionou: não é falha, é dado que não fecha o total.
      expect(result, isA<PlayRevenueForecastIncomplete>());
      final incomplete = result as PlayRevenueForecastIncomplete;
      expect(incomplete.unpricedInPeriodCount, 1);
      expect(incomplete.undatedContractCount, 0);
    });

    test('5b. sem contratos no período e nada pendente é zero real', () async {
      // Correção da revisão: um assinado ANTIGO sem valor, com evento FORA do
      // período, não pode mais transformar um "R$ 0,00" legítimo em um falso
      // "não consegui".
      final harness = adapterWith(
        contracts: [
          _contract(id: 'c-old', quoteId: 'q-missing'),
          _contract(id: 'c-dec', quoteId: 'q-dec'),
        ],
        snapshots: [
          _snapshot('c-old', DateTime(2024, 3, 3)),
          _snapshot('c-dec', DateTime(2026, 12, 9)),
        ],
        quoteTotals: {'q-dec': 100000},
      );

      final result = await lookup(harness.adapter);

      expect(result, isA<PlayRevenueForecastEmpty>());
    });

    test('5c. contrato sem data de evento não é reportado como falha de leitura',
        () async {
      final harness = adapterWith(
        contracts: [_contract(id: 'c-undated', quoteId: 'q1')],
        quoteTotals: {'q1': 100000},
      );

      final result = await lookup(harness.adapter);

      expect(result, isA<PlayRevenueForecastIncomplete>());
      final incomplete = result as PlayRevenueForecastIncomplete;
      expect(incomplete.undatedContractCount, 1);
      expect(incomplete.unpricedInPeriodCount, 0);
    });

    test('6. falha do repositório é admitida, não virá zero', () async {
      final service = ContractRevenueForecastService(
        contractQueryService: ContractQueryService(
          _BrokenContractRepository(),
        ),
        snapshotRepository: FakeContractEventSnapshotRepository(),
        quoteRepository: FakeQuoteRepository(),
      );

      final result = await lookup(ContractsPlayRevenueForecastAdapter(service));

      expect(result, isA<PlayRevenueForecastInternalFallback>());
    });

    test('7. a leitura é somente leitura: nenhuma escrita é disparada', () async {
      final harness = adapterWith(
        contracts: [_contract(id: 'c1', quoteId: 'q1')],
        snapshots: [_snapshot('c1', DateTime(2026, 11, 9))],
        quoteTotals: {'q1': 100000},
      );
      harness.contracts.shouldFailOnNextOperation = true;

      final result = await lookup(harness.adapter);

      expect(result, isA<PlayRevenueForecastFound>());
      // A flag continua armada: a soma inteira saiu de leituras.
      expect(harness.contracts.shouldFailOnNextOperation, isTrue);
    });

    test('8. a projeção identifica o contrato pelo número público, não pelo id',
        () async {
      final harness = adapterWith(
        contracts: [_contract(id: 'contract-secret-id', quoteId: 'quote-9')],
        snapshots: [_snapshot('contract-secret-id', DateTime(2026, 11, 9))],
        quoteTotals: {'quote-9': 100000},
      );

      final result = await lookup(harness.adapter) as PlayRevenueForecastFound;
      final contract = result.projection.contracts.single;

      expect(contract.publicNumber, 'CTR-2026-0001');
      expect(contract.totalCents, 100000);
    });
  });
}
