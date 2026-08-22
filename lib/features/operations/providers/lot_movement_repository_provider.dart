import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_movement_repository.dart';
import '../data/repositories/lot_movement_repository.dart';

final lotMovementRepositoryProvider = Provider<LotMovementRepository>((ref) {
  return DriftLotMovementRepository(ref.watch(appDatabaseProvider));
});
