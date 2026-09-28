import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_checkpoint_repository.dart';
import '../data/repositories/lot_checkpoint_repository.dart';

final lotCheckpointRepositoryProvider = Provider<LotCheckpointRepository>((
  ref,
) {
  return DriftLotCheckpointRepository(ref.watch(appDatabaseProvider));
});
