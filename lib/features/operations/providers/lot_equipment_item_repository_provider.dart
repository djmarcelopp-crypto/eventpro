import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_equipment_item_repository.dart';
import '../data/repositories/lot_equipment_item_repository.dart';

final lotEquipmentItemRepositoryProvider = Provider<LotEquipmentItemRepository>(
  (ref) {
    return DriftLotEquipmentItemRepository(ref.watch(appDatabaseProvider));
  },
);
