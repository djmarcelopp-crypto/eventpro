part of '../app_database.dart';

@DriftAccessor(tables: [AgendaQuickNotes])
class AgendaQuickNotesDao extends DatabaseAccessor<AppDatabase>
    with _$AgendaQuickNotesDaoMixin {
  AgendaQuickNotesDao(super.db);

  Future<List<AgendaQuickNoteRow>> getByDayKey(String dayKey) {
    return (select(agendaQuickNotes)
          ..where((row) => row.dayKey.equals(dayKey))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<List<AgendaQuickNoteRow>> getByOccupancyId(String occupancyId) {
    return (select(agendaQuickNotes)
          ..where((row) => row.occupancyId.equals(occupancyId))
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<List<AgendaQuickNoteRow>> getAll() {
    return (select(agendaQuickNotes)
          ..orderBy([(row) => OrderingTerm.asc(row.createdAt)]))
        .get();
  }

  Future<void> insertRow(AgendaQuickNotesCompanion row) {
    return into(agendaQuickNotes).insert(row);
  }

  Future<bool> updateRow(AgendaQuickNotesCompanion row) {
    return update(agendaQuickNotes).replace(row);
  }

  Future<bool> deleteById(String id) {
    return (delete(
      agendaQuickNotes,
    )..where((row) => row.id.equals(id))).go().then((rows) => rows > 0);
  }
}
