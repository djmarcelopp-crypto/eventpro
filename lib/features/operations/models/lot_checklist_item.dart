import 'lot_checklist_category.dart';

/// A checklist item of the operational lot.
///
/// The checklist is hybrid: items are generated from the quote profile
/// (equipment/team/vehicle) and can be extended/edited manually. It is tied
/// to the lot (never an orphan generic list).
class LotChecklistItem {
  const LotChecklistItem({
    required this.id,
    required this.lotId,
    required this.title,
    required this.category,
    required this.sortOrder,
    required this.createdAt,
    this.isDone = false,
    this.completedAt,
  });

  final String id;
  final String lotId;
  final String title;
  final LotChecklistCategory category;

  /// Manual ordering inside the lot checklist.
  final int sortOrder;

  final bool isDone;

  /// When the item was checked (`null` while not done).
  final DateTime? completedAt;

  final DateTime createdAt;

  LotChecklistItem markDone(DateTime at) {
    return copyWith(isDone: true, completedAt: at);
  }

  LotChecklistItem markUndone() {
    return copyWith(isDone: false, completedAt: null, clearCompletedAt: true);
  }

  LotChecklistItem copyWith({
    String? id,
    String? lotId,
    String? title,
    LotChecklistCategory? category,
    int? sortOrder,
    bool? isDone,
    DateTime? completedAt,
    DateTime? createdAt,
    bool clearCompletedAt = false,
  }) {
    return LotChecklistItem(
      id: id ?? this.id,
      lotId: lotId ?? this.lotId,
      title: title ?? this.title,
      category: category ?? this.category,
      sortOrder: sortOrder ?? this.sortOrder,
      isDone: isDone ?? this.isDone,
      completedAt: clearCompletedAt
          ? null
          : (completedAt ?? this.completedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is LotChecklistItem &&
            other.id == id &&
            other.lotId == lotId &&
            other.title == title &&
            other.category == category &&
            other.sortOrder == sortOrder &&
            other.isDone == isDone &&
            other.completedAt == completedAt &&
            other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        lotId,
        title,
        category,
        sortOrder,
        isDone,
        completedAt,
        createdAt,
      );
}
