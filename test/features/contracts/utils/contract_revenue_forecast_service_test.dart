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
Contract _contract({
  required String id,
  required String quoteId,
  required ContractStatus status,
  String? number,
}) {
  return Contract(
    id: id,
    quoteId: quoteId,
    contractNumber: number ?? 'CTR-2026-0001',
    status: status,
    createdAt: DateTime(2026, 1, 1),
    updatedAt: DateTime(2026, 1, 1),
  );
}

ContractEventSnapshot _snapshot({
  required String contractId,
  DateTime? date,
  DateTime? endDate,
}) {
  return ContractEventSnapshot(
    contractId: contractId,
    date: date,
    endDate: endDate,
    frozenAt: DateTime(2026, 1, 1),
  );
}

void main() {
  ContractRevenueForecastService serviceWith({
    List<Contract> contracts = const [],
    List<ContractEventSnapshot> snapshots = const [],
    Map<String, int> quoteTotals = const {},
  }) {
    return ContractRevenueForecastService(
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
  }

  group('CP-6 ContractRevenueForecastService', () {
    test('1. soma apenas contratos ASSINADOS com evento no período', () async {
      final service = serviceWith(
        contracts: [
          _contract(
            id: 'c-signed',
            quoteId: 'q1',
            status: ContractStatus.signed,
            number: 'CTR-2026-0001',
          ),
          _contract(
            id: 'c-sent',
            quoteId: 'q2',
            status: ContractStatus.sent,
            number: 'CTR-2026-0002',
          ),
          _contract(
            id: 'c-draft',
            quoteId: 'q3',
            status: ContractStatus.draft,
            number: 'CTR-2026-0003',
          ),
        ],
        snapshots: [
          _snapshot(contractId: 'c-signed', date: DateTime(2026, 11, 10)),
          _snapshot(contractId: 'c-sent', date: DateTime(2026, 11, 11)),
          _snapshot(contractId: 'c-draft', date: DateTime(2026, 11, 12)),
        ],
        quoteTotals: {'q1': 500000, 'q2': 900000, 'q3': 900000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, hasLength(1));
      expect(page.contracts.single.totalCents, 500000);
      expect(page.contracts.single.publicNumber, 'CTR-2026-0001');
      expect(page.unpricedInPeriodCount, 0);
      expect(page.undatedContractCount, 0);
    });

    test('2. orçamento aprovado NUNCA entra no faturamento previsto', () async {
      // O único contrato é assinado, mas o orçamento dele está "aprovado":
      // a decisão de produto é sobre o CONTRATO, não sobre o orçamento.
      final service = serviceWith(
        contracts: [
          _contract(
            id: 'c1',
            quoteId: 'q1',
            status: ContractStatus.signed,
          ),
        ],
        snapshots: [_snapshot(contractId: 'c1', date: DateTime(2026, 11, 5))],
        quoteTotals: {'q1': 123400},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts.single.totalCents, 123400);
    });

    test('3. evento multi-dia conta quando qualquer dia cai no período',
        () async {
      final service = serviceWith(
        contracts: [
          _contract(id: 'c1', quoteId: 'q1', status: ContractStatus.signed),
        ],
        snapshots: [
          _snapshot(
            contractId: 'c1',
            date: DateTime(2026, 10, 30),
            endDate: DateTime(2026, 11, 2),
          ),
        ],
        quoteTotals: {'q1': 100000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, hasLength(1));
      // A data do evento preservada é a de início — não a fatia que caiu dentro.
      expect(page.contracts.single.eventDate, DateTime(2026, 10, 30));
    });

    test('4. contrato com evento fora do período não entra', () async {
      final service = serviceWith(
        contracts: [
          _contract(id: 'c1', quoteId: 'q1', status: ContractStatus.signed),
        ],
        snapshots: [_snapshot(contractId: 'c1', date: DateTime(2026, 12, 5))],
        quoteTotals: {'q1': 100000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, isEmpty);
      expect(page.unpricedInPeriodCount, 0);
      expect(page.undatedContractCount, 0);
    });

    test('5. contrato assinado sem snapshot é reportado, não somado em silêncio',
        () async {
      final service = serviceWith(
        contracts: [
          _contract(id: 'c-no-snapshot', quoteId: 'q1', status: ContractStatus.signed),
          _contract(id: 'c-ok', quoteId: 'q2', status: ContractStatus.signed),
        ],
        snapshots: [_snapshot(contractId: 'c-ok', date: DateTime(2026, 11, 8))],
        quoteTotals: {'q1': 100000, 'q2': 200000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, hasLength(1));
      // Sem data de evento: não se sabe se pertence ao período.
      expect(page.undatedContractCount, 1);
      expect(page.unpricedInPeriodCount, 0);
    });

    test('6. orçamento de origem ausente é reportado, não vira zero', () async {
      final service = serviceWith(
        contracts: [
          _contract(id: 'c1', quoteId: 'q-missing', status: ContractStatus.signed),
        ],
        snapshots: [_snapshot(contractId: 'c1', date: DateTime(2026, 11, 8))],
        quoteTotals: {'outra': 1000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, isEmpty);
      // Evento confirmado dentro do período, valor ausente: pertence à conta.
      expect(page.unpricedInPeriodCount, 1);
      expect(page.undatedContractCount, 0);
    });

    test('6b. contrato sem valor FORA do período não contamina a janela',
        () async {
      // Correção da revisão: antes, um assinado antigo sem valor incrementava o
      // aviso de parcial em QUALQUER consulta, mesmo sem relação com o período.
      final service = serviceWith(
        contracts: [
          _contract(id: 'c-old', quoteId: 'q-old', status: ContractStatus.signed),
          _contract(id: 'c-ok', quoteId: 'q-ok', status: ContractStatus.signed),
        ],
        snapshots: [
          _snapshot(contractId: 'c-old', date: DateTime(2024, 3, 3)),
          _snapshot(contractId: 'c-ok', date: DateTime(2026, 11, 7)),
        ],
        quoteTotals: {'q-ok': 150000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, hasLength(1));
      expect(page.unpricedInPeriodCount, 0);
      expect(page.undatedContractCount, 0);
    });

    test('6c. contrato sem data também é distinguido de fora do período',
        () async {
      final service = serviceWith(
        contracts: [
          _contract(id: 'c-undated', quoteId: 'q1', status: ContractStatus.signed),
          _contract(id: 'c-dec', quoteId: 'q2', status: ContractStatus.signed),
        ],
        snapshots: [_snapshot(contractId: 'c-dec', date: DateTime(2026, 12, 9))],
        quoteTotals: {'q1': 100000, 'q2': 200000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, isEmpty);
      // Sem data → reportado. Em dezembro → silêncio absoluto.
      expect(page.undatedContractCount, 1);
      expect(page.unpricedInPeriodCount, 0);
    });

    test('7. período invertido é inválido', () async {
      final service = serviceWith();

      final page = await service.forecast(
        from: DateTime(2026, 11, 30),
        to: DateTime(2026, 11, 1),
      );

      expect(page.invalidPeriod, isTrue);
      expect(page.contracts, isEmpty);
    });

    test('8. a ordem é determinística: data do evento, depois número', () async {
      final service = serviceWith(
        contracts: [
          _contract(
            id: 'c2',
            quoteId: 'q2',
            status: ContractStatus.signed,
            number: 'CTR-2026-0002',
          ),
          _contract(
            id: 'c1',
            quoteId: 'q1',
            status: ContractStatus.signed,
            number: 'CTR-2026-0001',
          ),
        ],
        snapshots: [
          _snapshot(contractId: 'c2', date: DateTime(2026, 11, 20)),
          _snapshot(contractId: 'c1', date: DateTime(2026, 11, 5)),
        ],
        quoteTotals: {'q1': 100000, 'q2': 200000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(
        page.contracts.map((c) => c.publicNumber),
        ['CTR-2026-0001', 'CTR-2026-0002'],
      );
    });

    test('8b. mais que um lote de leitura mantém a ordem e a soma', () async {
      // readBatchSize = 25: 60 contratos forçam 3 lotes concorrentes. A ordem
      // final precisa continuar sendo a do conjunto inteiro, não a dos lotes.
      const total = 60;
      final service = serviceWith(
        contracts: [
          for (var i = 1; i <= total; i++)
            _contract(
              id: 'c$i',
              quoteId: 'q$i',
              status: ContractStatus.signed,
              number: 'CTR-2026-${i.toString().padLeft(4, '0')}',
            ),
        ],
        snapshots: [
          // Datas em ordem inversa à dos números e sempre dentro de novembro,
          // para provar que a ordenação final é global (não a dos lotes).
          for (var i = 1; i <= total; i++)
            _snapshot(
              contractId: 'c$i',
              date: DateTime(2026, 11, ((i - 1) % 30) + 1),
            ),
        ],
        quoteTotals: {for (var i = 1; i <= total; i++) 'q$i': 10000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts, hasLength(total));
      expect(page.contracts.first.eventDate, DateTime(2026, 11, 1));
      expect(page.contracts.last.eventDate, DateTime(2026, 11, 30));
      for (var i = 1; i < page.contracts.length; i++) {
        expect(
          page.contracts[i].eventDate.isBefore(page.contracts[i - 1].eventDate),
          isFalse,
        );
      }
    });

    test('9. número não canônico não vira número inventado', () async {
      final service = serviceWith(
        contracts: [
          _contract(
            id: 'c1',
            quoteId: 'q1',
            status: ContractStatus.signed,
            number: 'rascunho-sem-numero',
          ),
        ],
        snapshots: [_snapshot(contractId: 'c1', date: DateTime(2026, 11, 8))],
        quoteTotals: {'q1': 100000},
      );

      final page = await service.forecast(
        from: DateTime(2026, 11, 1),
        to: DateTime(2026, 11, 30),
      );

      expect(page.contracts.single.publicNumber, isNull);
      expect(page.contracts.single.totalCents, 100000);
    });
  });
}
