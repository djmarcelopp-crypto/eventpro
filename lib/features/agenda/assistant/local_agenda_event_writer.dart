import '../../assistant/domain/play_agenda_actions/play_agenda_actions.dart';
import '../models/agenda_block.dart';

/// CAMADA 2 — real implementation of [PlayAgendaEventWritePort].
///
/// It owns no persistence: both the write and the read-back are injected by the
/// composition root, so the DJ uses the **exact same flow the Agenda screen
/// uses** (`AgendaBlocksNotifier.addBlock` + `AgendaBlockRepository`) instead of
/// a second mechanism. Success is only reported after reading the record back
/// from that same persistence.
class LocalAgendaEventWriter implements PlayAgendaEventWritePort {
  LocalAgendaEventWriter({
    required this._write,
    required this._readAll,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<bool> Function(AgendaBlock draft) _write;
  final Future<List<AgendaBlock>> Function() _readAll;
  final DateTime Function() _clock;

  @override
  Future<PlayAgendaEventWriteResult> createEvent({
    required String title,
    required DateTime start,
    required DateTime end,
    String? notes,
  }) async {
    final cleanTitle = title.trim();
    final cleanNotes = notes?.trim();
    final now = _clock();
    final draft = AgendaBlock(
      id: '',
      title: cleanTitle,
      notes: (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
      start: start,
      end: end,
      createdAt: now,
      updatedAt: now,
    );

    final bool written;
    try {
      written = await _write(draft);
    } catch (_) {
      return const PlayAgendaEventWriteResult.failed(
        'houve um erro ao gravar na agenda',
      );
    }
    if (!written) {
      return const PlayAgendaEventWriteResult.failed(
        'a agenda não confirmou a gravação',
      );
    }

    // VERIFY_SUCCESS — only a real read of the same persistence confirms it.
    try {
      final blocks = await _readAll();
      for (final block in blocks) {
        if (block.title.trim() != cleanTitle) continue;
        if (!block.start.isAtSameMomentAs(start)) continue;
        if (!block.end.isAtSameMomentAs(end)) continue;
        return PlayAgendaEventWriteResult(
          succeeded: true,
          eventId: block.id,
          verified: PlayAgendaEventSnapshot(
            title: block.title,
            start: block.start,
            end: block.end,
            notes: block.notes,
          ),
        );
      }
    } catch (_) {
      return const PlayAgendaEventWriteResult.failed(
        'não foi possível confirmar a gravação na agenda',
      );
    }
    return const PlayAgendaEventWriteResult.failed(
      'o evento não apareceu na agenda depois de gravar',
    );
  }
}
