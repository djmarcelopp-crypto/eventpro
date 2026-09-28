import 'play_agenda_tool_id.dart';
import 'play_agenda_tool_request.dart';
import 'play_agenda_tool_result.dart';

/// PLAY Agenda tool port — the read-only tool surface of the DJ PRO AI for the
/// Agenda module.
///
/// The DJ (reasoning) never reads a repository directly: it asks a named tool
/// with structured parameters and receives structured, allowlisted facts. The
/// implementation lives in the agenda module and delegates to the same real
/// services the Agenda UI uses.
abstract class PlayAgendaToolPort {
  /// Runs one tool. Implementations must never mutate the ERP and must never
  /// invent records: an empty read is [PlayAgendaToolStatus.empty].
  Future<PlayAgendaToolResult> execute({
    required PlayAgendaToolRequest request,
    required bool enabled,
  });

  /// Whether this port answers the given tool.
  bool supports(PlayAgendaToolId toolId);

  /// Declared tool ids, in deterministic order.
  List<PlayAgendaToolId> toolIds();
}
