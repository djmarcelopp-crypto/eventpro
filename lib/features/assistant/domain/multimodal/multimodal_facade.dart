import 'multimodal_analysis.dart';
import 'multimodal_engine.dart';
import 'multimodal_input.dart';
import 'multimodal_manager.dart';
import 'multimodal_observability.dart';
import 'multimodal_requirement.dart';
import 'multimodal_risk.dart';
import 'multimodal_snapshot.dart';
import 'multimodal_summary.dart';

/// Pipeline handoff ending at Multimodal Intelligence (user confirmation next).
class MultimodalIntelligenceHandoff {
  const MultimodalIntelligenceHandoff({
    required this.snapshot,
    this.enrichmentSessionId,
    this.enrichmentWorkflowId,
  });

  final MultimodalSnapshot? snapshot;
  final String? enrichmentSessionId;
  final String? enrichmentWorkflowId;

  Map<String, Object?> toDeterministicMap() => {
    'hasSnapshot': snapshot != null,
    'analyses': snapshot?.analyses.length ?? 0,
    'observations': snapshot?.observations.length ?? 0,
    'enrichmentSessionId': enrichmentSessionId,
    'enrichmentWorkflowId': enrichmentWorkflowId,
    'executes': false,
    'persists': false,
    'writesContext': false,
    'writesMemory': false,
    'writesWorkflow': false,
    'writesTimeline': false,
    'createsDraft': false,
    'createsRecommendation': false,
    'createsInsight': false,
    'createsCommercialOpportunity': false,
    'firesSafeAction': false,
    'usesExternalAi': false,
    'interpretsRealMedia': false,
    'distinctFrom': 'assistant.media',
  };
}

/// FEATURE-002 facade — may *read* upstream ids for enrichment labels only.
///
/// Never mutates Conversation/Session/Context/Memory/Workflow/Timeline/
/// Recommendation/Insight/Intelligence/Commercial.
class LocalMultimodalFacade {
  LocalMultimodalFacade({
    LocalMultimodalEngine? engine,
    LocalMultimodalManager? manager,
    MultimodalObservability? observability,
    DateTime Function()? clock,
    this.canMultimodalIntelligence = false,
    this.enrichmentSessionId,
    this.enrichmentWorkflowId,
  }) : _clock = clock ?? DateTime.now,
       _observability = observability ?? const NoopMultimodalObservability() {
    _manager =
        manager ??
        LocalMultimodalManager(
          engine: engine,
          observability: _observability,
          clock: clock,
        );
    _engine = engine ?? _manager.engine;
  }

  final bool canMultimodalIntelligence;
  final String? enrichmentSessionId;
  final String? enrichmentWorkflowId;
  late final LocalMultimodalEngine _engine;
  late final LocalMultimodalManager _manager;
  final MultimodalObservability _observability;
  final DateTime Function() _clock;

  LocalMultimodalEngine get engine => _engine;
  LocalMultimodalManager get manager => _manager;

  MultimodalIntelligenceHandoff analyze({
    required List<MultimodalInput> inputs,
    String? tool,
  }) {
    final started = _clock().toUtc();
    if (!canMultimodalIntelligence) {
      _manager.trackInputs(inputs, tool: tool);
      return MultimodalIntelligenceHandoff(
        snapshot: null,
        enrichmentSessionId: enrichmentSessionId,
        enrichmentWorkflowId: enrichmentWorkflowId,
      );
    }

    _manager.trackInputs(inputs, tool: tool ?? 'assistant.multimodalAnalysis');
    final analyses = _engine.analyzeInputs(inputs, at: started);
    final snapshot = _engine.buildSnapshot(analyses, at: started);

    var unsupported = 0;
    var confirmations = 0;
    var failures = 0;
    var obs = 0;
    var findings = 0;
    var reqs = 0;
    var risks = 0;
    for (final a in analyses) {
      obs += a.observations.length;
      findings += a.findings.length;
      reqs += a.requirements.length;
      risks += a.risks.length;
      if (a.status == MultimodalAnalysisStatus.unsupported) unsupported++;
      if (a.status == MultimodalAnalysisStatus.failed) failures++;
      if (a.status == MultimodalAnalysisStatus.needsConfirmation) {
        confirmations++;
      }
      confirmations += a.findings
          .where((f) => f.requiresUserConfirmation)
          .length;
    }

    _manager.trackAnalysisResults(
      analyses: analyses.length,
      observations: obs,
      findings: findings,
      requirements: reqs,
      risks: risks,
      unsupported: unsupported,
      confirmations: confirmations,
      failures: failures,
      tool: tool ?? 'assistant.multimodalAnalysis',
    );

    return MultimodalIntelligenceHandoff(
      snapshot: snapshot,
      enrichmentSessionId: enrichmentSessionId,
      enrichmentWorkflowId: enrichmentWorkflowId,
    );
  }

  MultimodalSummary? multimodalSummary({
    required List<MultimodalInput> inputs,
    String? tool,
  }) {
    return analyze(
      inputs: inputs,
      tool: tool ?? 'assistant.multimodalSummary',
    ).snapshot?.summary;
  }

  List<dynamic> multimodalObservations({
    required List<MultimodalInput> inputs,
    String? tool,
  }) {
    return analyze(
          inputs: inputs,
          tool: tool ?? 'assistant.multimodalObservations',
        ).snapshot?.observations ??
        const [];
  }

  List<MultimodalRequirement> multimodalRequirements({
    required List<MultimodalInput> inputs,
    String? tool,
  }) {
    return analyze(
          inputs: inputs,
          tool: tool ?? 'assistant.multimodalRequirements',
        ).snapshot?.requirements ??
        const [];
  }

  List<MultimodalRisk> multimodalRisks({
    required List<MultimodalInput> inputs,
    String? tool,
  }) {
    return analyze(
          inputs: inputs,
          tool: tool ?? 'assistant.multimodalRisks',
        ).snapshot?.risks ??
        const [];
  }

  Map<String, Object?> statusMap() => {
    'enabled': canMultimodalIntelligence,
    'executes': false,
    'persists': false,
    'interpretsRealMedia': false,
    'usesCamera': false,
    'usesMicrophone': false,
    'usesHttp': false,
    'usesExternalAi': false,
    'writesContext': false,
    'writesMemory': false,
    'distinctFrom': 'assistant.media',
  };
}
