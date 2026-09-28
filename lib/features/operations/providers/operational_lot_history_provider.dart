import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot_history_entry.dart';
import '../utils/operational_lot_history_service.dart';
import 'lot_checkpoint_repository_provider.dart';
import 'lot_movement_repository_provider.dart';
import 'lot_status_history_repository_provider.dart';

/// Aggregated operational history (status changes + movements + checkpoints)
/// of a lot, time-ordered.
final operationalLotHistoryProvider =
    FutureProvider.family<List<OperationalLotHistoryEntry>, String>((
      ref,
      lotId,
    ) {
      final service = OperationalLotHistoryService(
        statusHistoryRepository: ref.watch(lotStatusHistoryRepositoryProvider),
        movementRepository: ref.watch(lotMovementRepositoryProvider),
        checkpointRepository: ref.watch(lotCheckpointRepositoryProvider),
      );
      return service.historyOf(lotId);
    });
