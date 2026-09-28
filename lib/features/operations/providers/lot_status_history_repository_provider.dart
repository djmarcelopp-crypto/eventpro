import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_status_history_repository.dart';
import '../data/repositories/lot_status_history_repository.dart';

final lotStatusHistoryRepositoryProvider = Provider<LotStatusHistoryRepository>(
  (ref) {
    return DriftLotStatusHistoryRepository(ref.watch(appDatabaseProvider));
  },
);
