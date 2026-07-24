import 'goal_type.dart';
import 'plan_status.dart';

/// Interpreted user intention — organize work only, never execute.
class Goal {
  const Goal({
    required this.id,
    required this.type,
    required this.title,
    required this.channel,
    required this.createdAt,
    this.sourceText = '',
    this.confidence = 1.0,
    this.contextHints = const {},
  });

  final String id;
  final GoalType type;
  final String title;
  final PlanningInputChannel channel;
  final DateTime createdAt;
  final String sourceText;
  final double confidence;
  final Map<String, Object?> contextHints;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.name,
    'title': title,
    'channel': channel.name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'confidence': confidence,
    'contextHints': contextHints,
    'executes': false,
  };
}

/// Request for [LocalGoalInterpreter].
class GoalInterpretRequest {
  const GoalInterpretRequest({
    required this.channel,
    this.sourceText = '',
    this.contextHints = const {},
    this.goalId,
  });

  final PlanningInputChannel channel;
  final String sourceText;
  final Map<String, Object?> contextHints;
  final String? goalId;
}
