import 'play_intent.dart';
import 'play_module_id.dart';
import 'play_plan.dart';
import 'play_plan_kind.dart';
import 'play_step.dart';

/// FEATURE-010 — builds a read-only consultation plan (never executes modules).
abstract class PlaySessionPlanner {
  PlayPlan buildPlan(PlayIntent intent);
}

class LocalPlaySessionPlanner implements PlaySessionPlanner {
  LocalPlaySessionPlanner({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  int _seq = 0;

  @override
  PlayPlan buildPlan(PlayIntent intent) {
    _seq++;
    final folded = intent.sourceText.toLowerCase();
    final modules = <PlayModuleId>[];
    var kind = PlayPlanKind.single;
    var reason = 'Consulta padrão';

    void add(PlayModuleId m) {
      if (!modules.contains(m)) modules.add(m);
    }

    // --- Setup / montagem → Sequential Lifecycle → Preparation → Daily → Brain
    if (folded.contains('posso começar a montagem') ||
        folded.contains('posso comecar a montagem') ||
        folded.contains('posso iniciar a montagem') ||
        folded.contains('iniciar a montagem') ||
        folded.contains('começar a montagem') ||
        folded.contains('comecar a montagem')) {
      kind = PlayPlanKind.sequential;
      reason =
          'Prontidão para montagem exige Lifecycle, Preparation, Daily e Brain';
      add(PlayModuleId.lifecycle);
      add(PlayModuleId.preparation);
      add(PlayModuleId.daily);
      add(PlayModuleId.brain);
    }
    // --- Daily single
    else if (folded.contains('como está meu dia') ||
        folded.contains('como esta meu dia') ||
        folded.contains('resumo do dia') ||
        folded.contains('meu dia') ||
        folded.contains('qual evento é prioridade') ||
        folded.contains('qual evento e prioridade') ||
        folded.contains('o que precisa da minha atenção') ||
        folded.contains('precisa da minha atencao')) {
      kind = PlayPlanKind.single;
      reason = 'Pergunta operacional do dia';
      add(PlayModuleId.daily);
    }
    // --- Preparation
    else if (folded.contains('meu evento está pronto') ||
        folded.contains('meu evento esta pronto') ||
        folded.contains('falta alguma coisa') ||
        folded.contains('ready check') ||
        folded.contains('está preparado') ||
        folded.contains('esta preparado')) {
      kind = PlayPlanKind.sequential;
      reason = 'Ready Check: Preparation + Lifecycle';
      add(PlayModuleId.preparation);
      add(PlayModuleId.lifecycle);
    }
    // --- Inconsistency / decision → merged brain path
    else if (folded.contains('existe alguma inconsistência') ||
        folded.contains('existe alguma inconsistencia') ||
        folded.contains('qual decisão devo tomar agora') ||
        folded.contains('qual decisao devo tomar agora') ||
        folded.contains('o que mais preocupa hoje') ||
        folded.contains('qual é a situação geral') ||
        folded.contains('qual e a situacao geral') ||
        folded.contains('situação geral') ||
        folded.contains('situacao geral') ||
        folded.contains('event brain') ||
        folded.contains('decision center')) {
      kind = PlayPlanKind.merged;
      reason = 'Visão executiva: Daily + Preparation + Brain (+ Lifecycle)';
      add(PlayModuleId.daily);
      add(PlayModuleId.preparation);
      add(PlayModuleId.lifecycle);
      add(PlayModuleId.brain);
    }
    // --- Parallel demo phrase
    else if (folded.contains('consulta paralela') ||
        folded.contains('em paralelo') ||
        folded.contains('parallel')) {
      kind = PlayPlanKind.parallel;
      reason = 'Consulta paralela solicitada';
      add(PlayModuleId.daily);
      add(PlayModuleId.commercial);
      add(PlayModuleId.proposal);
    }
    // --- Cross Module Insights (FEATURE-013)
    else if (folded.contains('insights entre módulos') ||
        folded.contains('insights entre modulos') ||
        folded.contains('correlação') ||
        folded.contains('correlacao') ||
        folded.contains('inconsistência entre módulos') ||
        folded.contains('inconsistencia entre modulos') ||
        folded.contains('relações do evento') ||
        folded.contains('relacoes do evento') ||
        folded.contains('cross module') ||
        folded.contains('cross-module')) {
      kind = PlayPlanKind.sequential;
      reason =
          'Cross Module Insights: Lifecycle → Preparation → Daily → Brain → '
          'Commercial → Proposal → Timeline → Insights';
      add(PlayModuleId.lifecycle);
      add(PlayModuleId.preparation);
      add(PlayModuleId.daily);
      add(PlayModuleId.brain);
      add(PlayModuleId.commercial);
      add(PlayModuleId.proposal);
      add(PlayModuleId.executiveTimeline);
      add(PlayModuleId.crossModuleInsights);
    }
    // --- Executive Timeline (FEATURE-012) — only when explicitly requested
    else if (folded.contains('linha do tempo') ||
        folded.contains('timeline') ||
        folded.contains('cronologia') ||
        folded.contains('sequência do evento') ||
        folded.contains('sequencia do evento') ||
        folded.contains('sequência operacional') ||
        folded.contains('sequencia operacional') ||
        folded.contains('visão cronológica') ||
        folded.contains('visao cronologica')) {
      kind = PlayPlanKind.sequential;
      reason =
          'Executive Timeline: Lifecycle → Preparation → Daily → Brain → Timeline';
      add(PlayModuleId.lifecycle);
      add(PlayModuleId.preparation);
      add(PlayModuleId.daily);
      add(PlayModuleId.brain);
      add(PlayModuleId.executiveTimeline);
    }
    // --- Lifecycle
    else if (folded.contains('como está meu evento') ||
        folded.contains('como esta meu evento') ||
        folded.contains('estamos atrasados') ||
        folded.contains('próximo passo') ||
        folded.contains('proximo passo') ||
        folded.contains('existe algum bloqueio') ||
        folded.contains('ciclo de vida') ||
        folded.contains('lifecycle') ||
        folded.contains('fase do evento')) {
      kind = PlayPlanKind.single;
      reason = 'Pergunta de ciclo de vida';
      add(PlayModuleId.lifecycle);
      if (folded.contains('existe algum bloqueio')) {
        kind = PlayPlanKind.sequential;
        reason = 'Bloqueios: Lifecycle + Preparation';
        add(PlayModuleId.preparation);
      }
    }
    // --- Proposal
    else if (folded.contains('proposta') ||
        folded.contains('posso enviar') ||
        folded.contains('pronto para proposta') ||
        folded.contains('checklist da proposta')) {
      kind = PlayPlanKind.single;
      reason = 'Pergunta comercial de proposta';
      add(PlayModuleId.proposal);
    }
    // --- Commercial
    else if (folded.contains('comercial') ||
        folded.contains('oportunidade') ||
        folded.contains('risco comercial')) {
      kind = PlayPlanKind.single;
      reason = 'Pergunta comercial';
      add(PlayModuleId.commercial);
    }
    // --- Operational
    else if (folded.contains('operacional') ||
        folded.contains('pendência') ||
        folded.contains('pendencia') ||
        folded.contains('situação do evento') ||
        folded.contains('situacao do evento')) {
      kind = PlayPlanKind.single;
      reason = 'Estado operacional';
      add(PlayModuleId.operational);
    }
    // --- Multimodal
    else if (folded.contains('foto') ||
        folded.contains('áudio') ||
        folded.contains('audio') ||
        folded.contains('transcri') ||
        folded.contains('imagem')) {
      kind = PlayPlanKind.single;
      reason = 'Entrada multimodal textual';
      add(PlayModuleId.multimodal);
    }
    // --- Multi-module sequential phrase
    else if (folded.contains('consulta múltipla') ||
        folded.contains('consulta multipla') ||
        folded.contains('vários módulos') ||
        folded.contains('varios modulos')) {
      kind = PlayPlanKind.sequential;
      reason = 'Consulta múltipla sequencial';
      add(PlayModuleId.lifecycle);
      add(PlayModuleId.daily);
      add(PlayModuleId.preparation);
    } else {
      kind = PlayPlanKind.single;
      reason = 'Fallback operacional';
      add(PlayModuleId.operational);
    }

    // Enforce: no module twice (already via add).
    final steps = <PlayStep>[];
    for (var i = 0; i < modules.length; i++) {
      steps.add(
        PlayStep(
          id: 'step-${i + 1}',
          module: modules[i],
          order: i + 1,
          parallelGroup: kind == PlayPlanKind.parallel ? 1 : null,
        ),
      );
    }

    if (kind == PlayPlanKind.single && steps.length > 1) {
      kind = PlayPlanKind.sequential;
    }
    if (kind == PlayPlanKind.merged && steps.length == 1) {
      kind = PlayPlanKind.single;
    }

    final ts = _clock().toUtc().millisecondsSinceEpoch;
    return PlayPlan(
      id: 'plan-$_seq-$ts',
      kind: kind,
      steps: steps,
      reason: reason,
    );
  }
}
