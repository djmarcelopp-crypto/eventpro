import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_operational_lot_repository.dart';
import '../data/repositories/operational_lot_repository.dart';

final operationalLotRepositoryProvider = Provider<OperationalLotRepository>((
  ref,
) {
  return DriftOperationalLotRepository(ref.watch(appDatabaseProvider));
});
