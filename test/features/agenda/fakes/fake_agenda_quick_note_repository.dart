import 'package:eventpro/features/agenda/data/repositories/agenda_quick_note_repository.dart';
import 'package:eventpro/features/agenda/models/agenda_quick_note.dart';

/// PLAY 024 §4/§5 — repositório em memória de Notas Rápidas para testes,
/// espelhando o contrato Drift sem necessidade de banco real.
class FakeAgendaQuickNoteRepository implements AgendaQuickNoteRepository {
  FakeAgendaQuickNoteRepository({List<AgendaQuickNote>? initialNotes})
    : _notes = List<AgendaQuickNote>.from(initialNotes ?? const []);

  final List<AgendaQuickNote> _notes;

  @override
  Future<List<AgendaQuickNote>> listAll() async =>
      List<AgendaQuickNote>.unmodifiable(_notes);

  @override
  Future<List<AgendaQuickNote>> listByDayKey(String dayKey) async =>
      _notes.where((note) => note.dayKey == dayKey).toList(growable: false);

  @override
  Future<List<AgendaQuickNote>> listByOccupancyId(String occupancyId) async =>
      _notes
          .where((note) => note.occupancyId == occupancyId)
          .toList(growable: false);

  @override
  Future<void> insert(AgendaQuickNote note) async {
    _notes.add(note);
  }

  @override
  Future<void> update(AgendaQuickNote note) async {
    final index = _notes.indexWhere((item) => item.id == note.id);
    if (index == -1) {
      throw StateError('AgendaQuickNote not found for update: ${note.id}');
    }
    _notes[index] = note;
  }

  @override
  Future<void> delete(String id) async {
    _notes.removeWhere((note) => note.id == id);
  }
}
