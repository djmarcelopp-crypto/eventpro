import 'package:eventpro/features/assistant/domain/play_revenue_forecast/play_revenue_forecast.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/contracts/assistant/contracts_play_revenue_forecast_adapter.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/utils/contract_query_service.dart';
import 'package:eventpro/features/contracts/utils/contract_revenue_forecast_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../contracts/fakes/fake_contract_event_snapshot_repository.dart';
import '../../../contracts/fakes/fake_contract_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';
import '../../../quotes/quotes_test_helpers.dart';
import 'play_reply_expectations.dart';

void main() {
  // Fixed clock: "mês que vem" must land on November 2026 deterministically.
  final now = DateTime.utc(2026, 10, 15, 12);

  Contract contract({
    required String id,
    required String quoteId,
    required String number,
    ContractStatus status = ContractStatus.signed,
  }) {
    return Contract(
      id: id,
      quoteId: quoteId,
      contractNumber: number,
      status: status,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );
  }

  ContractEventSnapshot snapshot(String contractId, DateTime date) {
    return ContractEventSnapshot(
      contractId: contractId,
      date: date,
      frozenAt: DateTime(2026, 1, 1),
    );
  }

  ContractsPlayRevenueForecastAdapter adapterWith({
    List<Contract> contracts = const [],
    List<ContractEventSnapshot> snapshots = const [],
    Map<String, int> quoteTotals = const {},
  }) {
    final service = ContractRevenueForecastService(
      contractQueryService: ContractQueryService(
        FakeContractRepository(initialContracts: contracts),
      ),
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
    return ContractsPlayRevenueForecastAdapter(service);
  }

  PlayLocalPipeline pipelineWith(PlayRevenueForecastPort? port) {
    return PlayLocalPipeline(
      capabilities: AssistantCapabilities.localPlayUi(),
      revenueForecastPort: port,
      clock: () => now,
    );
  }

  group('CP-6 faturamento previsto no pipeline', () {
    test('1. soma os contratos assinados e responde determinísticamente',
        () async {
      final port = adapterWith(
        contracts: [
          contract(
            id: 'c1',
            quoteId: 'q1',
            number: 'CTR-2026-0001',
          ),
          contract(
            id: 'c2',
            quoteId: 'q2',
            number: 'CTR-2026-0002',
          ),
          // Não assinado: nunca entra.
          contract(
            id: 'c3',
            quoteId: 'q3',
            number: 'CTR-2026-0003',
            status: ContractStatus.sent,
          ),
        ],
        snapshots: [
          snapshot('c1', DateTime(2026, 11, 6)),
          snapshot('c2', DateTime(2026, 11, 21)),
          snapshot('c3', DateTime(2026, 11, 21)),
        ],
        quoteTotals: {'q1': 500000, 'q2': 250000, 'q3': 900000},
      );

      final result = await pipelineWith(
        port,
      ).process('Quanto vou faturar com os eventos do mês que vem?');

      expect(result.replyText, contains('Faturamento previsto'));
      expect(result.replyText, contains('R\$ 7.500,00'));
      expect(result.replyText, contains('2 contratos assinados'));
      expect(result.replyText, contains('CTR-2026-0001'));
      expect(result.replyText, isNot(contains('CTR-2026-0003')));
      expect(result.replyText, isNot(contains('R\$ 9.000,00')));
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expectConversationalReply(result.replyText);
    });

    test('2. sem port o turno não é sequestrado', () async {
      final result = await pipelineWith(
        null,
      ).process('Quanto vou faturar com os eventos do mês que vem?');

      expect(result.replyText, isNot(contains('Faturamento previsto')));
    });

    test('3. pergunta de faturamento emitido segue fora do escopo', () async {
      final port = adapterWith(
        contracts: [contract(id: 'c1', quoteId: 'q1', number: 'CTR-2026-0001')],
        snapshots: [snapshot('c1', DateTime(2026, 11, 6))],
        quoteTotals: {'q1': 500000},
      );

      final result = await pipelineWith(
        port,
      ).process('Emite uma nota fiscal do evento de novembro?');

      expect(result.replyText, isNot(contains('Faturamento previsto')));
    });

    test('4. sem período o assistente pergunta; não soma janela inventada',
        () async {
      final port = adapterWith(
        contracts: [contract(id: 'c1', quoteId: 'q1', number: 'CTR-2026-0001')],
        snapshots: [snapshot('c1', DateTime(2026, 11, 6))],
        quoteTotals: {'q1': 500000},
      );

      final result = await pipelineWith(port).process('Quanto vou faturar?');

      expect(result.replyText, isNot(contains('R\$')));
      expect(result.replyText.toLowerCase(), contains('me diz o período'));
    });

    test('5. um turno de agenda não é afetado pelo port', () async {
      final port = adapterWith();

      final result = await pipelineWith(
        port,
      ).process('Quais são meus compromissos de amanhã?');

      expect(result.replyText, isNot(contains('Faturamento previsto')));
    });

    test('6. período sem assinados é R\$ 0,00 — não é falha de leitura',
        () async {
      final port = adapterWith(
        contracts: [
          contract(
            id: 'c-dec',
            quoteId: 'q-dec',
            number: 'CTR-2026-0009',
          ),
        ],
        snapshots: [snapshot('c-dec', DateTime(2026, 12, 9))],
        quoteTotals: {'q-dec': 500000},
      );

      final result = await pipelineWith(
        port,
      ).process('Quanto vou faturar com os eventos do mês que vem?');

      expect(result.replyText, contains('R\$ 0,00'));
      expect(result.replyText.toLowerCase(), isNot(contains('não consegui')));
    });

    test('7. dado incompleto não vira zero nem pede retry', () async {
      final port = adapterWith(
        contracts: [
          contract(
            id: 'c1',
            quoteId: 'q-missing',
            number: 'CTR-2026-0001',
          ),
        ],
        snapshots: [snapshot('c1', DateTime(2026, 11, 9))],
      );

      final result = await pipelineWith(
        port,
      ).process('Quanto vou faturar com os eventos do mês que vem?');

      expect(result.replyText, isNot(contains('R\$ 0,00')));
      expect(result.replyText.contains('sem valor localizado'), isTrue);
      expect(result.replyText.toLowerCase(), isNot(contains('tenta de novo')));
    });
  });
}
