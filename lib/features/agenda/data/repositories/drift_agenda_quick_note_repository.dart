import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/agenda/data/mappers/agenda_quick_note_mapper.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_quick_note_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_quick_note.dart';

class DriftAgendaQuickNoteRepository implements AgendaQuickNoteRepository {
  DriftAgendaQuickNoteRepository(this._database);

  final AppDatabase _database;

  @override
  Future<List<AgendaQuickNote>> listAll() async {
    final rows = await _database.agendaQuickNotesDao.getAll();
    return rows.map(AgendaQuickNoteMapper.toDomain).toList(growable: false);
  }

  @override
  Future<List<AgendaQuickNote>> listByDayKey(String dayKey) async {
    final rows = await _database.agendaQuickNotesDao.getByDayKey(dayKey);
    return rows.map(AgendaQuickNoteMapper.toDomain).toList(growable: false);
  }

  @override
  Future<List<AgendaQuickNote>> listByOccupancyId(String occupancyId) async {
    final rows = await _database.agendaQuickNotesDao.getByOccupancyId(
      occupancyId,
    );
    return rows.map(AgendaQuickNoteMapper.toDomain).toList(growable: false);
  }

  @override
  Future<void> insert(AgendaQuickNote note) async {
    await _database.agendaQuickNotesDao.insertRow(
      AgendaQuickNoteMapper.toInsertCompanion(note),
    );
  }

  @override
  Future<void> update(AgendaQuickNote note) async {
    final updated = await _database.agendaQuickNotesDao.updateRow(
      AgendaQuickNoteMapper.toUpdateCompanion(note),
    );
    if (!updated) {
      throw StateError('AgendaQuickNote not found for update: ${note.id}');
    }
  }

  @override
  Future<void> delete(String id) async {
    final deleted = await _database.agendaQuickNotesDao.deleteById(id);
    if (!deleted) {
      throw StateError('AgendaQuickNote not found for delete: $id');
    }
  }
}
