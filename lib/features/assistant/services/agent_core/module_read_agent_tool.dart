import '../../domain/agent_core/agent_core.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../models/assistant_read_filter.dart';
import '../../models/assistant_read_pagination.dart';
import '../assistant_capabilities.dart';

/// FASE 1 — generic read tool over an existing ERP module adapter.
///
/// One instance per catalogue read tool (`search_quotes`, `search_client`, …).
/// It does **not** reimplement anything: it maps the tool arguments onto the
/// already-wired [PlayModuleQueryPort], which delegates to the per-module
/// adapters the assistant stack already uses.
class ModuleReadAgentTool implements AgentToolHandler {
  ModuleReadAgentTool({
    required this.name,
    required this.module,
    required this.port,
    this.nameFilterField,
    this.numberFilterField,
  });

  @override
  final String name;

  final PlayModule module;
  final PlayModuleQueryPort port;

  /// Filter field that receives `nameContains` / `plateContains`.
  final String? nameFilterField;

  /// Filter field that receives `numberContains` / `publicNumber`.
  final String? numberFilterField;

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final filters = <AssistantReadFilter>[];

    void addFilter(String field, String operator, String? value) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      filters.add(
        AssistantReadFilter(field: field, operator: operator, value: trimmed),
      );
    }

    final nameContains =
        call.stringArg('nameContains') ?? call.stringArg('plateContains');
    if (nameFilterField != null) {
      addFilter(nameFilterField!, 'contains', nameContains);
    }

    addFilter(
      numberFilterField ?? 'number',
      'contains',
      call.stringArg('numberContains'),
    );
    if (numberFilterField != null) {
      addFilter(numberFilterField!, 'eq', call.stringArg('publicNumber'));
      addFilter(numberFilterField!, 'eq', call.stringArg('plate'));
    }

    addFilter('status', 'eq', call.stringArg('status'));

    final result = await port.query(
      request: PlayModuleQueryRequest(
        module: module,
        filters: filters,
        windowFrom: _parseDate(call.stringArg('dateFrom')),
        windowTo: _parseDate(call.stringArg('dateTo')),
        pagination: const AssistantReadPagination(),
      ),
      capabilities: context.capabilities ?? const AssistantCapabilities(),
    );

    if (result.failureMessage != null && result.records.isEmpty) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: result.failureMessage!,
      );
    }
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'module': module.name,
        'kind': result.kind.name,
        'totalMatched': result.totalMatched,
        'records': [
          for (final record in result.records)
            {
              'displayName': record.displayName,
              'attributes': record.attributes,
            },
        ],
      },
    );
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }
}
