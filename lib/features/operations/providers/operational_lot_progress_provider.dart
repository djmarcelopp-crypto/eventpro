import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot_progress.dart';
import 'lot_checklist_items_controller.dart';
import 'lot_equipment_items_controller.dart';

/// Derived operational progress of a lot, computed from its children and
/// exposed through the domain's [OperationalLotProgress] model (the same
/// derived object used by tests/domain, not re-implemented in the UI).
final operationalLotProgressProvider =
    FutureProvider.family<OperationalLotProgress, String>(
      (ref, lotId) async {
        final equipment = await ref.watch(
          lotEquipmentItemsProvider(lotId).future,
        );
        final checklist = await ref.watch(
          lotChecklistItemsProvider(lotId).future,
        );

        return OperationalLotProgress(
          equipmentTotal: equipment.length,
          equipmentSeparated: equipment
              .where((item) => item.isFullySeparated)
              .length,
          equipmentChecked:
              equipment.where((item) => item.isFullyChecked).length,
          equipmentReturned: equipment
              .where((item) => !item.hasReturnDiscrepancy)
              .length,
          checklistTotal: checklist.length,
          checklistDone: checklist.where((item) => item.isDone).length,
        );
      },
    );
