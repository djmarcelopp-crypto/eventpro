import '../../services/assistant_capabilities.dart';
import 'play_module_query_request.dart';
import 'play_module_query_result.dart';

/// Read-only PLAY port for cross-module structured queries.
///
/// Implementations live in the assistant module and delegate to per-module
/// adapters. Never mutates the ERP and never exposes ERP ids to PLAY.
abstract class PlayModuleQueryPort {
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  });
}
