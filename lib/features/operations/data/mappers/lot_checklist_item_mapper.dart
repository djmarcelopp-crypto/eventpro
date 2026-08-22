import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/operations/models/lot_checklist_category.dart';
import 'package:eventpro/features/operations/models/lot_checklist_item.dart';

abstract class LotChecklistItemMapper {
  static LotChecklistItem toDomain(LotChecklistItemRow row) {
    return LotChecklistItem(
      id: row.id,
      lotId: row.lotId,
      title: row.title,
      category: LotChecklistCategory.values.byName(row.category),
      sortOrder: row.sortOrder,
      isDone: row.isDone,
      completedAt: row.completedAt == null
          ? null
          : TimestampConverter.fromUtcMillis(row.completedAt!),
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
    );
  }

  static LotChecklistItemsCompanion toInsertCompanion(LotChecklistItem item) {
    return LotChecklistItemsCompanion.insert(
      id: item.id,
      lotId: item.lotId,
      title: item.title,
      category: item.category.name,
      sortOrder: item.sortOrder,
      isDone: Value(item.isDone),
      completedAt: Value(
        item.completedAt == null
            ? null
            : TimestampConverter.toUtcMillis(item.completedAt!),
      ),
      createdAt: TimestampConverter.toUtcMillis(item.createdAt),
    );
  }

  static LotChecklistItemsCompanion toUpdateCompanion(LotChecklistItem item) {
    return LotChecklistItemsCompanion(
      id: Value(item.id),
      lotId: Value(item.lotId),
      title: Value(item.title),
      category: Value(item.category.name),
      sortOrder: Value(item.sortOrder),
      isDone: Value(item.isDone),
      completedAt: Value(
        item.completedAt == null
            ? null
            : TimestampConverter.toUtcMillis(item.completedAt!),
      ),
      createdAt: Value(TimestampConverter.toUtcMillis(item.createdAt)),
    );
  }
}
