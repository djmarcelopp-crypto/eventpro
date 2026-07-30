import '../../services/assistant_capabilities.dart';
import 'play_quote_summary_lookup_result.dart';

/// Read-only PLAY port for quote summary by public number.
///
/// Implementations live in the quotes module. PLAY never imports quotes types.
abstract class PlayQuoteSummaryPort {
  Future<PlayQuoteSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  });
}
