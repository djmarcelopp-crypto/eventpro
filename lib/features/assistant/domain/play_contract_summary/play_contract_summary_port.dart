import '../../services/assistant_capabilities.dart';
import 'play_contract_summary_lookup_result.dart';

/// Read-only PLAY port for contract summary by public number.
///
/// Implementations live in the contracts module. PLAY never imports contracts
/// types. The port exposes lookup only: no create/edit/approve/cancel method
/// exists, by design.
abstract class PlayContractSummaryPort {
  Future<PlayContractSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  });
}
