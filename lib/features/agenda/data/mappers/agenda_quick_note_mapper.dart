import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/agenda/models/agenda_quick_note.dart';

/// Mapeia linhas Drift de "agenda_quick_notes" para o domínio
/// [AgendaQuickNote] e vice-versa (companions de inserção/atualização).
class AgendaQuickNoteMapper {
  AgendaQuickNoteMapper._();

  static AgendaQuickNote toDomain(AgendaQuickNoteRow row) {
    return AgendaQuickNote(
      id: row.id,
      dayKey: row.dayKey,
      occupancyId: row.occupancyId,
      noteText: row.noteText,
      done: row.done,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
    );
  }

  static AgendaQuickNotesCompanion toInsertCompanion(AgendaQuickNote note) {
    return AgendaQuickNotesCompanion.insert(
      id: note.id,
      dayKey: Value(note.dayKey),
      occupancyId: Value(note.occupancyId),
      noteText: note.noteText,
      done: note.done,
      createdAt: note.createdAt.millisecondsSinceEpoch,
    );
  }

  static AgendaQuickNotesCompanion toUpdateCompanion(AgendaQuickNote note) {
    return AgendaQuickNotesCompanion(
      id: Value(note.id),
      dayKey: Value(note.dayKey),
      occupancyId: Value(note.occupancyId),
      noteText: Value(note.noteText),
      done: Value(note.done),
      createdAt: Value(note.createdAt.millisecondsSinceEpoch),
    );
  }
}
