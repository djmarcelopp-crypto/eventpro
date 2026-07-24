import 'recommendation.dart';
import 'recommendation_engine.dart';
import 'recommendation_priority.dart';

/// In-memory registry helpers for operational recommendations.
class LocalRecommendationManager {
  LocalRecommendationManager({LocalRecommendationEngine? engine})
    : _engine = engine ?? LocalRecommendationEngine();

  final LocalRecommendationEngine _engine;

  LocalRecommendationEngine get engine => _engine;

  List<Recommendation> get all => _engine.items.values.toList();

  int pendingCount({DateTime? at}) => _engine
      .findRecommendations(const RecommendationQuery(pendingOnly: true), at: at)
      .length;

  int criticalCount({DateTime? at}) => _engine
      .findRecommendations(const RecommendationQuery(pendingOnly: true), at: at)
      .where((r) => r.priority == RecommendationPriority.critical)
      .length;

  int expiredCount({DateTime? at}) => _engine
      .findRecommendations(
        const RecommendationQuery(includeExpired: true),
        at: at,
      )
      .where((r) => r.isExpired(at))
      .length;
}
