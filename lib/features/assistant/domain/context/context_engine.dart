import '../drafts/draft_action.dart';
import '../drafts/draft_types.dart';
import '../planning/execution_plan.dart';
import '../planning/goal.dart';
import '../planning/goal_type.dart';
import 'context_entity.dart';
import 'context_reference.dart';
import 'context_snapshot.dart';
import 'context_status.dart';
import 'context_summary.dart';
import 'conversation_context.dart';

/// CP-2 — keeps ephemeral operational session state (never ERP persistence).
abstract class ConversationContextEngine {
  ConversationContext get current;
  ContextSnapshot snapshot({DateTime? at});
  ContextSummary summarize();
  ConversationContext rememberGoal(Goal goal, {DateTime? at});
  ConversationContext rememberPlan(ExecutionPlan plan, {DateTime? at});
  ConversationContext rememberDraft(DraftAction draft, {DateTime? at});
  ConversationContext trackEntity(ContextEntity entity, {DateTime? at});
  ConversationContext trackReference(
    ContextReference reference, {
    DateTime? at,
  });
  ConversationContext setPending(List<String> items, {DateTime? at});
  ConversationContext markWaitingConfirmation({DateTime? at});
  ConversationContext markCompleted({DateTime? at});
  ConversationContext markCancelled({DateTime? at});
  ConversationContext clear({DateTime? at});
}

class LocalConversationContextEngine implements ConversationContextEngine {
  LocalConversationContextEngine({
    String? sessionId,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _context = ConversationContext(
         sessionId: sessionId ?? 'ctx-session',
         updatedAt: (clock ?? DateTime.now)().toUtc(),
       );

  final DateTime Function() _clock;
  ConversationContext _context;

  @override
  ConversationContext get current => _context;

  @override
  ContextSnapshot snapshot({DateTime? at}) {
    final captured = (at ?? _clock()).toUtc();
    return ContextSnapshot(
      capturedAt: captured,
      status: _context.status,
      summary: summarize(),
      goal: _context.activeGoal,
      plan: _context.activePlan,
      draft: _context.activeDraft,
      references: _context.references,
      entities: _context.entities,
      capabilitiesUsed: _context.capabilitiesUsed,
      lastAction: _context.lastAction,
      pendingItems: _context.pendingItems,
    );
  }

  @override
  ContextSummary summarize() {
    final status = _context.status;
    final goal = _context.activeGoal;
    final draft = _context.activeDraft;

    if (status == ContextStatus.idle && goal == null && draft == null) {
      return const ContextSummary(
        message: 'Nenhuma operação em andamento.',
        status: ContextStatus.idle,
      );
    }
    if (status == ContextStatus.waitingConfirmation ||
        draft?.status == DraftStatus.awaitingConfirmation) {
      return ContextSummary(
        message: 'Há um Draft aguardando confirmação.',
        status: ContextStatus.waitingConfirmation,
        activeGoalLabel: goal?.type.labelPt,
        activeDraftLabel: draft?.type.labelPt,
        pendingCount: _context.pendingItems.length,
      );
    }
    if (status == ContextStatus.completed) {
      return ContextSummary(
        message: 'Operação concluída nesta sessão (sem persistência ERP).',
        status: ContextStatus.completed,
        activeGoalLabel: goal?.type.labelPt,
        activeDraftLabel: draft?.type.labelPt,
      );
    }
    if (status == ContextStatus.cancelled) {
      return const ContextSummary(
        message: 'Contexto operacional cancelado.',
        status: ContextStatus.cancelled,
      );
    }
    if (goal != null) {
      final verb = switch (goal.type) {
        GoalType.registerClient => 'Estamos cadastrando um novo cliente.',
        GoalType.createEvent => 'Estamos criando um evento.',
        GoalType.createContract => 'Estamos criando um contrato.',
        GoalType.createProduct => 'Estamos criando um produto.',
        GoalType.registerEquipment => 'Estamos cadastrando um equipamento.',
        GoalType.scheduleVisit => 'Estamos agendando uma visita.',
        GoalType.registerOpportunity => 'Estamos registrando uma oportunidade.',
        GoalType.unknown => 'Há uma operação em andamento.',
      };
      return ContextSummary(
        message: verb,
        status: ContextStatus.inProgress,
        activeGoalLabel: goal.type.labelPt,
        activeDraftLabel: draft?.type.labelPt,
        pendingCount: _context.pendingItems.length,
      );
    }
    return ContextSummary(
      message: 'Há uma operação em andamento.',
      status: status,
      pendingCount: _context.pendingItems.length,
    );
  }

  @override
  ConversationContext rememberGoal(Goal goal, {DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      status: ContextStatus.inProgress,
      activeGoal: goal,
      lastAction: 'rememberGoal',
      capabilitiesUsed: _mergeCaps(_context.capabilitiesUsed, 'goal'),
      entities: _upsertEntity(
        _context.entities,
        ContextEntity(
          id: goal.id,
          kind: 'goal',
          label: goal.type.labelPt,
          attributes: {'type': goal.type.name},
        ),
      ),
      references: _upsertReference(
        _context.references,
        ContextReference(
          id: 'ref-${goal.id}',
          kind: 'goal',
          value: goal.sourceText.isEmpty ? goal.title : goal.sourceText,
        ),
      ),
    );
    return _context;
  }

  @override
  ConversationContext rememberPlan(ExecutionPlan plan, {DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      status: ContextStatus.inProgress,
      activePlan: plan,
      lastAction: 'rememberPlan',
      capabilitiesUsed: _mergeCaps(_context.capabilitiesUsed, 'plan'),
      pendingItems: [
        ..._context.pendingItems.where((p) => !p.startsWith('step:')),
        for (final s in plan.steps)
          if (s.status.name != 'completed') 'step:${s.id}',
      ],
    );
    return _context;
  }

  @override
  ConversationContext rememberDraft(DraftAction draft, {DateTime? at}) {
    final waiting = draft.status == DraftStatus.awaitingConfirmation;
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      status: waiting
          ? ContextStatus.waitingConfirmation
          : ContextStatus.inProgress,
      activeDraft: draft,
      lastAction: 'rememberDraft',
      capabilitiesUsed: _mergeCaps(_context.capabilitiesUsed, 'draft'),
      pendingItems: waiting
          ? [..._context.pendingItems, 'draft:${draft.id}:confirmation']
          : _context.pendingItems,
      entities: _upsertEntity(
        _context.entities,
        ContextEntity(
          id: draft.id,
          kind: 'draft',
          label: draft.type.labelPt,
          attributes: {'status': draft.status.name},
        ),
      ),
    );
    return _context;
  }

  @override
  ConversationContext trackEntity(ContextEntity entity, {DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      entities: _upsertEntity(_context.entities, entity),
      lastAction: 'trackEntity',
      status: _context.status == ContextStatus.idle
          ? ContextStatus.inProgress
          : _context.status,
    );
    return _context;
  }

  @override
  ConversationContext trackReference(
    ContextReference reference, {
    DateTime? at,
  }) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      references: _upsertReference(_context.references, reference),
      lastAction: 'trackReference',
    );
    return _context;
  }

  @override
  ConversationContext setPending(List<String> items, {DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      pendingItems: List.unmodifiable(items),
      lastAction: 'setPending',
    );
    return _context;
  }

  @override
  ConversationContext markWaitingConfirmation({DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      status: ContextStatus.waitingConfirmation,
      lastAction: 'markWaitingConfirmation',
    );
    return _context;
  }

  @override
  ConversationContext markCompleted({DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      status: ContextStatus.completed,
      lastAction: 'markCompleted',
      pendingItems: const [],
    );
    return _context;
  }

  @override
  ConversationContext markCancelled({DateTime? at}) {
    _context = _context.copyWith(
      updatedAt: (at ?? _clock()).toUtc(),
      status: ContextStatus.cancelled,
      lastAction: 'markCancelled',
      pendingItems: const [],
    );
    return _context;
  }

  @override
  ConversationContext clear({DateTime? at}) {
    _context = ConversationContext(
      sessionId: _context.sessionId,
      updatedAt: (at ?? _clock()).toUtc(),
      status: ContextStatus.idle,
      lastAction: 'clearContext',
    );
    return _context;
  }

  List<String> _mergeCaps(List<String> current, String cap) {
    if (current.contains(cap)) return current;
    return List.unmodifiable([...current, cap]);
  }

  List<ContextEntity> _upsertEntity(
    List<ContextEntity> list,
    ContextEntity entity,
  ) {
    final next = [...list.where((e) => e.id != entity.id), entity];
    return List.unmodifiable(next);
  }

  List<ContextReference> _upsertReference(
    List<ContextReference> list,
    ContextReference reference,
  ) {
    final next = [...list.where((r) => r.id != reference.id), reference];
    return List.unmodifiable(next);
  }
}
