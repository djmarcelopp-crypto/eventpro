import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_checklist_item_repository.dart';
import '../data/repositories/lot_checklist_item_repository.dart';

final lotChecklistItemRepositoryProvider =
    Provider<LotChecklistItemRepository>((ref) {
      return DriftLotChecklistItemRepository(ref.watch(appDatabaseProvider));
    });
