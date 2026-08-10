import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/agenda_quick_note_repository.dart';
import '../models/agenda_quick_note.dart';
import 'agenda_block_clock_provider.dart';
import 'agenda_quick_note_repository_provider.dart';

/// Notas rápidas da Agenda (PLAY 024 §4/§5) — persistidas em SQLite/Drift,
/// vinculadas ao `occupancyId` de um compromisso e exibidas apenas no painel
/// de detalhes. NÃO criam evento.
class AgendaQuickNotesNotifier extends AsyncNotifier<List<AgendaQuickNote>> {
  static const _uuid = Uuid();

  AgendaQuickNoteRepository get _repository =>
      ref.read(agendaQuickNoteRepositoryProvider);

  DateTime _now() => ref.read(agendaBlockClockProvider)();

  @override
  Future<List<AgendaQuickNote>> build() async => const [];

  List<AgendaQuickNote> get _current => state.value ?? const [];

  void hydrate(List<AgendaQuickNote> notes) {
    state = AsyncValue.data(notes);
  }

  List<AgendaQuickNote> byDay(String dayKey) {
    return _current
        .where((note) => note.dayKey == dayKey)
        .toList(growable: false);
  }

  List<AgendaQuickNote> byOccupancy(String occupancyId) {
    return _current
        .where((note) => note.occupancyId == occupancyId)
        .toList(growable: false);
  }

  /// Cria uma nota rápida para [dayKey] (obrigatório) e, opcionalmente,
  /// vinculada a [occupancyId]. Retorna o texto persistido ou `null` em caso
  /// de erro.
  Future<String?> add(
    String dayKey, {
    required String text,
    String? occupancyId,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final note = AgendaQuickNote(
      id: _uuid.v7(),
      dayKey: dayKey,
      noteText: trimmed,
      done: false,
      createdAt: _now(),
      occupancyId: occupancyId,
    );
    try {
      await _repository.insert(note);
      state = AsyncValue.data([..._current, note]);
      return note.noteText;
    } catch (_) {
      return null;
    }
  }

  Future<bool> setDone(String id, bool done) async {
    final existing = _current.where((note) => note.id == id).firstOrNull;
    if (existing == null) {
      return false;
    }
    final updated = existing.copyWith(done: done);
    try {
      await _repository.update(updated);
      state = AsyncValue.data([
        for (final note in _current)
          if (note.id == id) updated else note,
      ]);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> delete(String id) async {
    try {
      await _repository.delete(id);
      state = AsyncValue.data([
        for (final note in _current)
          if (note.id != id) note,
      ]);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final agendaQuickNotesProvider =
    AsyncNotifierProvider<AgendaQuickNotesNotifier, List<AgendaQuickNote>>(
      AgendaQuickNotesNotifier.new,
    );
