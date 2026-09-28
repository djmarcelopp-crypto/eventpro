import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/contracts/utils/contract_event_snapshot_freezer.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/utils/quote_event_revision_service.dart';

import '../../contracts/fakes/fake_contract_event_snapshot_repository.dart';
import 'quote_event_revision_fixtures.dart';

/// Garante que a revisão pós-aprovação dos dados do evento NÃO toca no
/// snapshot já congelado do contrato.
///
/// A regra aprovada é: o `ContractEventSnapshot` congela na criação do contrato
/// e não acompanha correções posteriores do orçamento. Se este teste passar a
/// falhar, alguém acoplou revisão de orçamento a contrato.
void main() {
  const freezer = ContractEventSnapshotFreezer();

  test('revisar o orçamento não altera o snapshot do contrato', () async {
    final contracts = FakeContractEventSnapshotRepository();

    final current = approvedQuote(
      event: const QuoteEventSnapshot(
        name: 'Festa de 15 anos',
        guestCount: 100,
        honoreeName: 'Ana',
      ),
    );

    // Contrato criado antes da revisão: congela 'Ana'.
    await contracts.insert(
      freezer.freeze(
        contractId: 'contract-1',
        event: current.eventSnapshot,
        frozenAt: DateTime(2026, 9, 20, 10, 0),
      ),
    );

    final service = QuoteEventRevisionService(
      clock: () => DateTime(2026, 9, 22, 23, 0),
      idGenerator: sequentialRevisionIds(),
    );

    final result = service.revise(
      current: current,
      proposed: current.copyWith(
        eventSnapshot: current.eventSnapshot.copyWith(
          honoreeName: 'Ana Beatriz',
          guestCount: 120,
        ),
      ),
    );

    expect(result.status, QuoteEventRevisionStatus.success);
    expect(result.quote!.eventSnapshot.honoreeName, 'Ana Beatriz');

    // O contrato continua contando a história original.
    final frozen = await contracts.findByContractId('contract-1');
    expect(frozen, isNotNull);
    expect(frozen!.honoreeName, 'Ana');
    expect(frozen.guestCount, 100);
    expect(frozen.frozenAt, DateTime(2026, 9, 20, 10, 0));
  });

  test('revisão recusada não produz orçamento e nada é escrito em contrato',
      () async {
    final contracts = FakeContractEventSnapshotRepository();
    final current = approvedQuote(
      event: QuoteEventSnapshot(
        date: DateTime(2026, 9, 15),
        honoreeName: 'Ana',
      ),
    );

    await contracts.insert(
      freezer.freeze(
        contractId: 'contract-1',
        event: current.eventSnapshot,
        frozenAt: DateTime(2026, 9, 20, 10, 0),
      ),
    );

    final service = QuoteEventRevisionService(
      clock: () => DateTime(2026, 9, 22, 23, 0),
      idGenerator: sequentialRevisionIds(),
    );

    final result = service.revise(
      current: current,
      proposed: current.copyWith(
        eventSnapshot: current.eventSnapshot.copyWith(
          date: DateTime(2026, 9, 16),
          honoreeName: 'Beatriz',
        ),
      ),
    );

    expect(result.status, QuoteEventRevisionStatus.blocked);

    final frozen = await contracts.findByContractId('contract-1');
    expect(frozen!.honoreeName, 'Ana');
    expect(frozen.date, DateTime(2026, 9, 15));
  });
}
