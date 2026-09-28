import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';

/// Domain contract for persisting [ContractEventSnapshot] records.
///
/// Storage-agnostic: no Drift implementation here.
///
/// O snapshot é imutável por definição: uma vez gravado, não há atualização
/// nem exclusão explícita (a remoção acompanha o contrato, por `cascade`).
abstract class ContractEventSnapshotRepository {
  Future<ContractEventSnapshot?> findByContractId(String contractId);

  Future<void> insert(ContractEventSnapshot snapshot);
}
