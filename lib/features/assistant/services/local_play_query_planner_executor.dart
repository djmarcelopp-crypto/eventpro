import '../domain/play_module_query/play_module_query.dart';
import '../domain/play_query_planner/play_query_planner.dart';
import 'assistant_capabilities.dart';

/// C3 plan executor — plans and then executes the plan through the C2
/// [PlayModuleQueryPort].
///
/// The planner stays pure (deterministic); this service is the only place
/// that translates a [PlayQueryPlan] into [PlayModuleQueryRequest] calls.
/// Never mutates the ERP and never exposes ERP ids to PLAY.
class LocalPlayQueryPlannerExecutor {
  LocalPlayQueryPlannerExecutor({
    required this._port,
    PlayQueryPlanner? planner,
  }) : _planner = planner ?? const PlayQueryPlanner();

  final PlayModuleQueryPort _port;
  final PlayQueryPlanner _planner;

  PlayQueryPlanner get planner => _planner;

  Future<PlayQueryPlannerExecutionResult> execute({
    required PlayQueryPlannerInput input,
    required AssistantCapabilities capabilities,
  }) async {
    final plan = _planner.plan(input);
    if (!plan.isQuery || plan.steps.isEmpty) {
      return PlayQueryPlannerExecutionResult(plan: plan, executed: false);
    }

    final results = <String, PlayModuleQueryResult>{};
    final sequence = <String>[];
    for (final step in plan.steps) {
      final result = await _port.query(
        request: PlayModuleQueryRequest(
          module: step.module,
          filters: step.filters,
          windowFrom: step.windowFrom,
          windowTo: step.windowTo,
          periodStart: step.periodStart,
          periodEnd: step.periodEnd,
          agendaTool: step.agendaTool,
          projection: step.projection,
          sorting: step.sorting,
          pagination: step.pagination,
        ),
        capabilities: capabilities,
      );
      results[step.module.name] = result;
      sequence.add(step.module.name);
    }

    return PlayQueryPlannerExecutionResult(
      plan: plan,
      results: results,
      executed: true,
      sequence: sequence,
    );
  }
}
