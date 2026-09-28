import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/lot_status_history_service.dart';
import 'lot_status_history_repository_provider.dart';
import 'operations_clock_provider.dart';

/// Composes [LotStatusHistoryService] with its repository contract.
final lotStatusHistoryServiceProvider = Provider<LotStatusHistoryService>((
  ref,
) {
  return LotStatusHistoryService(
    historyRepository: ref.watch(lotStatusHistoryRepositoryProvider),
    clock: ref.watch(operationsClockProvider),
  );
});
