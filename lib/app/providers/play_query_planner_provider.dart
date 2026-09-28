import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/services/local_play_query_planner_executor.dart';

import 'play_module_query_provider.dart';

/// App composition root for the C3 Query Planner executor.
///
/// Reuses the C2 [playModuleQueryPortProvider] — no second concurrent
/// abstraction. PLAY receives the executor via constructor injection.
final playQueryPlannerExecutorProvider =
    Provider<LocalPlayQueryPlannerExecutor>((ref) {
      final port = ref.watch(playModuleQueryPortProvider);
      return LocalPlayQueryPlannerExecutor(port: port);
    });
