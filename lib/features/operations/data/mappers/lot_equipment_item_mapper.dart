import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';

abstract class LotEquipmentItemMapper {
  static LotEquipmentItem toDomain(LotEquipmentItemRow row) {
    return LotEquipmentItem(
      id: row.id,
      lotId: row.lotId,
      equipmentId: row.equipmentId,
      equipmentName: row.equipmentName,
      plannedQuantity: row.plannedQuantity,
      separatedQuantity: row.separatedQuantity,
      checkedQuantity: row.checkedQuantity,
      departureQuantity: row.departureQuantity,
      returnQuantity: row.returnQuantity,
      observation: row.observation,
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
    );
  }

  static LotEquipmentItemsCompanion toInsertCompanion(LotEquipmentItem item) {
    return LotEquipmentItemsCompanion.insert(
      id: item.id,
      lotId: item.lotId,
      equipmentId: item.equipmentId,
      equipmentName: item.equipmentName,
      plannedQuantity: item.plannedQuantity,
      separatedQuantity: Value(item.separatedQuantity),
      checkedQuantity: Value(item.checkedQuantity),
      departureQuantity: Value(item.departureQuantity),
      returnQuantity: Value(item.returnQuantity),
      observation: Value(item.observation),
      createdAt: TimestampConverter.toUtcMillis(item.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(item.updatedAt),
    );
  }

  static LotEquipmentItemsCompanion toUpdateCompanion(LotEquipmentItem item) {
    return LotEquipmentItemsCompanion(
      id: Value(item.id),
      lotId: Value(item.lotId),
      equipmentId: Value(item.equipmentId),
      equipmentName: Value(item.equipmentName),
      plannedQuantity: Value(item.plannedQuantity),
      separatedQuantity: Value(item.separatedQuantity),
      checkedQuantity: Value(item.checkedQuantity),
      departureQuantity: Value(item.departureQuantity),
      returnQuantity: Value(item.returnQuantity),
      observation: Value(item.observation),
      createdAt: Value(TimestampConverter.toUtcMillis(item.createdAt)),
      updatedAt: Value(TimestampConverter.toUtcMillis(item.updatedAt)),
    );
  }
}
