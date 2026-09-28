import '../domain/context_memory/context_entity_kind.dart';
import '../domain/context_memory/conversation_context.dart';
import '../domain/model_provider/assistant_model_provider_port.dart';
import '../domain/operational_memory/operational_conversation_state.dart';
import '../domain/play_date_resolution/play_date_resolution_resolver.dart';
import '../domain/play_model_context/play_model_context.dart';
import '../domain/play_model_context/play_model_conversation_turn.dart';
import '../domain/play_module_query/play_module_query.dart';
import '../domain/play_query_planner/play_query_planner.dart';
import 'assistant_capabilities.dart';
import 'local_play_model_context_selector.dart';
import 'local_play_model_request_builder.dart';
import 'local_play_query_planner_executor.dart';
import 'play_model_orchestrator.dart';

/// C5.3 — deterministic orchestrator implementation.
///
/// Drives C1 (date resolution) → C3 (planner) → C2 (module query port) →
/// context selection → request builder → [AssistantModelProviderPort].
/// A provider failure surfaces as a structured error on the response — never
/// hidden as a successful reply.
class LocalPlayModelOrchestrator implements PlayModelOrchestrator {
  LocalPlayModelOrchestrator({
    required this.port,
    required this._moduleQueryPort,
    PlayQueryPlanner? planner,
    LocalPlayDateResolver? dateResolver,
    PlayModelContextSelector? selector,
    PlayModelRequestBuilder? builder,
    DateTime Function()? clock,
  }) : _planner = planner ?? const PlayQueryPlanner(),
       _dateResolver = dateResolver ?? LocalPlayDateResolver(clock: clock),
       _selector = selector ?? const LocalPlayModelContextSelector(),
       _builder = builder ?? const LocalPlayModelRequestBuilder();

  final AssistantModelProviderPort port;
  final PlayModuleQueryPort _moduleQueryPort;
  final PlayQueryPlanner _planner;
  final LocalPlayDateResolver _dateResolver;
  final PlayModelContextSelector _selector;
  final PlayModelRequestBuilder _builder;

  @override
  Future<PlayModelOrchestratorTurn> run({
    required String sourceText,
    required AssistantCapabilities capabilities,
    required ConversationContext context,
    String? intentTypeName,
    List<PlayModelConversationTurn> history = const [],
  }) async {
    final dateResolution = _dateResolver.resolve(sourceText);
    final fields = <String, Object?>{
      ...dateResolution.toFields(),
      ..._namedFields(sourceText, context),
    };
    final input = PlayQueryPlannerInput(
      sourceText: sourceText,
      intentTypeName: intentTypeName ?? 'unknown',
      capabilities: capabilities,
      fields: fields,
    );
    final executor = LocalPlayQueryPlannerExecutor(
      port: _moduleQueryPort,
      planner: _planner,
    );
    final execution = await executor.execute(
      input: input,
      capabilities: capabilities,
    );
    return runWithExecution(
      sourceText: sourceText,
      execution: execution,
      context: context,
      history: history,
    );
  }

  @override
  Future<PlayModelOrchestratorTurn> runWithExecution({
    required String sourceText,
    required PlayQueryPlannerExecutionResult execution,
    required ConversationContext context,
    OperationalConversationState? operationalState,
    List<PlayModelConversationTurn> history = const [],
  }) async {
    final selection = _selector.select(
      execution: execution,
      context: context,
      sourceText: sourceText,
    );
    final request = _builder.build(
      sourceText: sourceText,
      selection: selection,
      operationalState: operationalState,
      history: history,
    );
    final response = await port.complete(request);
    return PlayModelOrchestratorTurn(
      response: response,
      selection: selection,
      execution: execution,
      // FEATURE-023 — the exact user block sent, reused as the next turn's
      // history entry so follow-ups keep the same grounded records.
      serializedUserBlock: request.lastUserText,
    );
  }

  /// Light, deterministic field extraction for C3: only entity labels the
  /// conversation already knows, plus inline "para X" client references.
  Map<String, Object?> _namedFields(
    String sourceText,
    ConversationContext context,
  ) {
    final result = <String, Object?>{};
    for (final entity in context.session.entities) {
      switch (entity.kind) {
        case ContextEntityKind.client:
          result['client'] ??= entity.label;
        case ContextEntityKind.event:
          result['event'] ??= entity.label;
        case ContextEntityKind.proposal:
          result['proposal'] ??= entity.label;
        case ContextEntityKind.team:
        case ContextEntityKind.subject:
        case ContextEntityKind.other:
          break;
      }
    }
    final inline = RegExp(
      r'\bpara\s+o\s+cliente\s+([A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\s]{1,24})',
      caseSensitive: false,
    ).firstMatch(sourceText);
    if (inline != null) result['client'] = inline.group(1)!.trim();
    return result;
  }
}
