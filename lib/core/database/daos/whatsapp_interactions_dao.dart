part of '../app_database.dart';

/// WHATSAPP MVP (D1) — DAO do registro local de interações WhatsApp.
@DriftAccessor(tables: [WhatsAppInteractions])
class WhatsAppInteractionsDao extends DatabaseAccessor<AppDatabase>
    with _$WhatsAppInteractionsDaoMixin {
  WhatsAppInteractionsDao(super.db);

  Future<List<WhatsAppInteractionRow>> getAllOrdered() {
    return (select(whatsAppInteractions)..orderBy([
          (row) => OrderingTerm.desc(row.createdAt),
          (row) => OrderingTerm.desc(row.id),
        ]))
        .get();
  }

  Future<WhatsAppInteractionRow?> findById(String id) {
    return (select(
      whatsAppInteractions,
    )..where((row) => row.id.equals(id))).getSingleOrNull();
  }

  Future<WhatsAppInteractionRow?> findByWamid(String wamid) {
    return (select(
      whatsAppInteractions,
    )..where((row) => row.wamid.equals(wamid))).getSingleOrNull();
  }

  Future<bool> existsWamid(String wamid) async {
    final row = await findByWamid(wamid);
    return row != null;
  }

  Future<void> insertRow(WhatsAppInteractionsCompanion row) {
    return into(whatsAppInteractions).insert(row);
  }

  Future<void> updateRow(WhatsAppInteractionsCompanion row) {
    return into(whatsAppInteractions).insertOnConflictUpdate(row);
  }

  Future<int> deleteById(String id) async {
    return (delete(
      whatsAppInteractions,
    )..where((row) => row.id.equals(id))).go();
  }
}
