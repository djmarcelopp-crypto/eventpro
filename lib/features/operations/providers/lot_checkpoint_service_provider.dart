import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/lot_checkpoint_service.dart';
import 'lot_checkpoint_repository_provider.dart';
import 'operational_lot_repository_provider.dart';
import 'operations_clock_provider.dart';

/// Composes [LotCheckpointService] with its repository contracts.
final lotCheckpointServiceProvider = Provider<LotCheckpointService>((ref) {
  return LotCheckpointService(
    checkpointRepository: ref.watch(lotCheckpointRepositoryProvider),
    lotRepository: ref.watch(operationalLotRepositoryProvider),
    clock: ref.watch(operationsClockProvider),
  );
});
