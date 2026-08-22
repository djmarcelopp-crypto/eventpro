/// Outcome of `EquipmentService.delete`.
enum EquipmentDeleteStatus {
  deleted,
  notFound,
  failure,

  /// The row was deleted but the committed photo could not be removed from
  /// local storage. Mirrors Catalog's cleanup-warning semantics.
  deletedWithImageCleanupWarning,
}

class EquipmentDeleteResult {
  const EquipmentDeleteResult({required this.status});

  final EquipmentDeleteStatus status;

  bool get isDeleted => status == EquipmentDeleteStatus.deleted;

  /// `true` when the item was removed, even if photo cleanup warned.
  bool get isRemoved =>
      status == EquipmentDeleteStatus.deleted ||
      status == EquipmentDeleteStatus.deletedWithImageCleanupWarning;
}
