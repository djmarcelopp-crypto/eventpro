import 'goal.dart';
import 'goal_type.dart';

/// CP-2 — interprets conversation/chat into a [Goal] (never executes).
abstract class GoalInterpreter {
  Goal interpret(GoalInterpretRequest request, {DateTime? createdAt});
}

class LocalGoalInterpreter implements GoalInterpreter {
  const LocalGoalInterpreter();

  @override
  Goal interpret(GoalInterpretRequest request, {DateTime? createdAt}) {
    final at = (createdAt ?? DateTime.now()).toUtc();
    final type = _inferType(request.sourceText);
    return Goal(
      id: request.goalId ?? 'goal-${type.name}-${at.millisecondsSinceEpoch}',
      type: type,
      title: type.labelPt,
      channel: request.channel,
      createdAt: at,
      sourceText: request.sourceText,
      confidence: type == GoalType.unknown ? 0.2 : 0.9,
      contextHints: Map.unmodifiable(request.contextHints),
    );
  }

  GoalType _inferType(String source) {
    final t = source.toLowerCase();
    if (_has(t, const [
      'cadastrar cliente',
      'criar cliente',
      'novo cliente',
      'register client',
    ])) {
      return GoalType.registerClient;
    }
    if (_has(t, const [
      'criar evento',
      'cadastrar evento',
      'novo evento',
      'create event',
    ])) {
      return GoalType.createEvent;
    }
    if (_has(t, const ['criar contrato', 'novo contrato', 'create contract'])) {
      return GoalType.createContract;
    }
    if (_has(t, const [
      'criar produto',
      'cadastrar produto',
      'novo produto',
      'create product',
    ])) {
      return GoalType.createProduct;
    }
    if (_has(t, const [
      'cadastrar equipamento',
      'criar equipamento',
      'novo equipamento',
      'register equipment',
    ])) {
      return GoalType.registerEquipment;
    }
    if (_has(t, const ['agendar visita', 'marcar visita', 'schedule visit'])) {
      return GoalType.scheduleVisit;
    }
    if (_has(t, const [
      'registrar oportunidade',
      'nova oportunidade',
      'register opportunity',
    ])) {
      return GoalType.registerOpportunity;
    }
    return GoalType.unknown;
  }

  bool _has(String text, List<String> phrases) {
    for (final p in phrases) {
      if (text.contains(p)) return true;
    }
    return false;
  }
}
