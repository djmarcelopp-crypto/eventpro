import 'package:eventpro/features/agenda/models/agenda_quick_note.dart';

abstract class AgendaQuickNoteRepository {
  Future<List<AgendaQuickNote>> listAll();

  Future<List<AgendaQuickNote>> listByDayKey(String dayKey);

  Future<List<AgendaQuickNote>> listByOccupancyId(String occupancyId);

  Future<void> insert(AgendaQuickNote note);

  Future<void> update(AgendaQuickNote note);

  Future<void> delete(String id);
}
