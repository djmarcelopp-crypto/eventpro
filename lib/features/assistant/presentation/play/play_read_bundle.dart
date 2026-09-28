import '../../domain/commercial/commercial.dart';
import '../../domain/cross_module_insights/cross_module_insights.dart';
import '../../domain/daily_operations/daily_operations.dart';
import '../../domain/event_brain/event_brain.dart';
import '../../domain/event_preparation/event_preparation.dart';
import '../../domain/executive_timeline/executive_timeline.dart';
import '../../domain/intelligence/intelligence.dart';
import '../../domain/lifecycle/lifecycle.dart';
import '../../domain/proposal/proposal.dart';

/// CP-P5 — as leituras de módulo de um turno, reunidas em um único lugar.
///
/// Liga **uma vez** o contexto do turno (`proposedFields`, `sessionId`, `tool`)
/// que antes era repetido em cada uma das 20 chamadas de facade espalhadas pelo
/// `process`. O `sourceText` continua sendo passado por quem lê, de propósito:
///
/// * os blocos de *timeline* e *cross-insights* leem `effectiveText` com
///   `enrichFromUpstream: false` (exceto lifecycle);
/// * os blocos *individuais* de cada módulo leem `rawText` com
///   `enrichFromUpstream: true`.
///
/// São duas famílias de leitura **legitimamente diferentes**. Esconder essa
/// diferença dentro do bundle seria alterar resultado, então ela fica visível no
/// call site.
///
/// ## Escopo: movimento puro — sem dedupe
///
/// O bundle **não** memoriza, **não** compartilha e **não** remove nenhuma
/// chamada. Cada facade continua sendo chamada o mesmo número de vezes, na mesma
/// ordem, com os mesmos argumentos. Isso é deliberado: as facades são
/// *stateful* — incrementam contadores internos (`_summaries++`,
/// `_timelineViewed++`, …) e registram observações via `_observer.record(...)`.
/// Deduplicar reduziria o número de observações gravadas por turno, ou seja,
/// mudaria o stream de telemetria. Fica para uma decisão explícita futura.
///
/// A ordem das chamadas e os `try/catch` que as envolvem permanecem no
/// pipeline.
class PlayReadBundle {
  const PlayReadBundle({
    required this.lifecycle,
    required this.preparation,
    required this.daily,
    required this.brain,
    required this.proposal,
    required this.commercial,
    required this.intelligence,
    required this.executiveTimeline,
    required this.crossModuleInsights,
    required this.proposedFields,
    required this.sessionId,
    required this.tool,
  });

  final LocalLifecycleFacade lifecycle;
  final LocalPreparationFacade preparation;
  final LocalDailyOperationsFacade daily;
  final LocalEventBrainFacade brain;
  final LocalProposalFacade proposal;
  final LocalCommercialFacade commercial;
  final LocalIntelligenceFacade intelligence;
  final LocalExecutiveTimelineFacade executiveTimeline;
  final LocalCrossModuleInsightsFacade crossModuleInsights;

  /// Turn context bound once for every read below.
  final Map<String, Object?> proposedFields;
  final String? sessionId;
  final String? tool;

  LifecycleCopilotHandoff analyzeLifecycle(
    String sourceText, {
    required bool enrichFromUpstream,
  }) {
    return lifecycle.analyze(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
      enrichFromUpstream: enrichFromUpstream,
    );
  }

  PreparationHandoff analyzePreparation(
    String sourceText, {
    required bool enrichFromUpstream,
  }) {
    return preparation.analyze(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
      enrichFromUpstream: enrichFromUpstream,
    );
  }

  DailyOperationsHandoff analyzeDaily(
    String sourceText, {
    required bool enrichFromUpstream,
  }) {
    return daily.analyze(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
      enrichFromUpstream: enrichFromUpstream,
    );
  }

  EventBrainHandoff analyzeBrain(
    String sourceText, {
    required bool enrichFromUpstream,
  }) {
    return brain.analyze(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
      enrichFromUpstream: enrichFromUpstream,
    );
  }

  ProposalCopilotHandoff analyzeProposal(
    String sourceText, {
    required bool enrichFromUpstream,
  }) {
    return proposal.analyze(
      sourceText: sourceText,
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
      enrichFromUpstream: enrichFromUpstream,
    );
  }

  /// Commercial reads always plan against the guarded source.
  CommercialCopilotHandoff runCommercial(String rawText) {
    return commercial.runPipeline(
      sourceText: _safeSource(rawText),
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
    );
  }

  /// Operational reads always plan against the guarded source.
  OperationalIntelligenceHandoff runIntelligence(String rawText) {
    return intelligence.runPipeline(
      sourceText: _safeSource(rawText),
      proposedFields: proposedFields,
      sessionId: sessionId,
      tool: tool,
    );
  }

  ExecutiveTimelineHandoff? buildTimeline({
    required LifecycleSnapshot? lifecycle,
    required PreparationSnapshot? preparation,
    required DailyOperationSnapshot? daily,
    required EventBrainSnapshot? brain,
  }) {
    return executiveTimeline.build(
      lifecycle: lifecycle,
      preparation: preparation,
      daily: daily,
      brain: brain,
      proposedFields: proposedFields,
      tool: tool,
    );
  }

  CrossModuleInsightsHandoff? buildCrossModuleInsights({
    required LifecycleSnapshot? lifecycle,
    required PreparationSnapshot? preparation,
    required DailyOperationSnapshot? daily,
    required EventBrainSnapshot? brain,
    required CommercialSnapshot? commercial,
    required ProposalSnapshot? proposal,
    required ExecutiveTimeline? executiveTimeline,
  }) {
    return crossModuleInsights.build(
      lifecycle: lifecycle,
      preparation: preparation,
      daily: daily,
      brain: brain,
      commercial: commercial,
      proposal: proposal,
      executiveTimeline: executiveTimeline,
      proposedFields: proposedFields,
      tool: tool,
    );
  }

  /// Prefer phrases the planning pipeline already understands.
  ///
  /// Movido verbatim do pipeline: mantém as leituras de commercial/intelligence
  /// sobre a mesma fonte guardada de antes.
  static String _safeSource(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('criar evento') ||
        lower.contains('cadastrar cliente') ||
        lower.contains('criar contrato') ||
        lower.contains('criar produto')) {
      return raw;
    }
    if (lower.contains('cliente')) return 'Cadastrar cliente Acme';
    if (lower.contains('contrato')) return 'Criar contrato';
    return 'Criar evento';
  }
}
