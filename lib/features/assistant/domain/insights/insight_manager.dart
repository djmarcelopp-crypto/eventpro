import 'insight.dart';
import 'insight_engine.dart';
import 'insight_severity.dart';

/// In-memory registry helpers for operational insights.
class LocalInsightManager {
  LocalInsightManager({LocalInsightEngine? engine})
    : _engine = engine ?? LocalInsightEngine();

  final LocalInsightEngine _engine;

  LocalInsightEngine get engine => _engine;

  List<Insight> get all => _engine.items.values.toList();

  int activeCount() =>
      _engine.findInsights(const InsightQuery(activeOnly: true)).length;

  int warningCount() => _engine
      .findInsights(const InsightQuery(activeOnly: true))
      .where((i) => i.severity == InsightSeverity.warning)
      .length;

  int criticalCount() => _engine
      .findInsights(const InsightQuery(activeOnly: true))
      .where(
        (i) =>
            i.severity == InsightSeverity.critical ||
            i.severity == InsightSeverity.high,
      )
      .length;

  int dismissedCount() => _engine.items.values.where((i) => i.dismissed).length;
}
