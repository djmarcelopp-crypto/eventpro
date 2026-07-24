import 'intelligence_engine.dart';
import 'intelligence_state.dart';
import 'operational_intelligence.dart';

/// In-memory registry helpers for operational intelligence.
class LocalIntelligenceManager {
  LocalIntelligenceManager({LocalOperationalIntelligenceEngine? engine})
    : _engine = engine ?? LocalOperationalIntelligenceEngine();

  final LocalOperationalIntelligenceEngine _engine;

  LocalOperationalIntelligenceEngine get engine => _engine;

  List<OperationalIntelligence> get all => _engine.items.values.toList();

  int criticalCount() => _engine.items.values
      .where((i) => i.state.overallStatus == OverallStatus.critical)
      .length;

  int healthyCount() => _engine.items.values
      .where((i) => i.state.overallStatus == OverallStatus.healthy)
      .length;

  int attentionOrWorse() => _engine.items.values
      .where((i) => i.state.overallStatus.rank >= OverallStatus.attention.rank)
      .length;
}
