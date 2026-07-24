import 'intelligence_state.dart';
import 'intelligence_snapshot.dart';

/// Top-level operational intelligence package (orchestrate only).
class OperationalIntelligence {
  const OperationalIntelligence({
    required this.intelligenceId,
    required this.state,
    required this.snapshot,
  });

  final String intelligenceId;
  final OperationalState state;
  final OperationalIntelligenceSnapshot snapshot;

  Map<String, Object?> toDeterministicMap() => {
    'intelligenceId': intelligenceId,
    'state': state.toDeterministicMap(),
    'snapshot': snapshot.toDeterministicMap(),
    'executes': false,
    'persists': false,
    'altersWorkflow': false,
    'altersTimeline': false,
    'altersMemory': false,
    'createsDraft': false,
    'firesSafeAction': false,
  };
}
