import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/agenda/assistant/local_agenda_action_planner.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_event_writer.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_actions/play_agenda_actions.dart';

import 'play_module_query_provider.dart';

/// CAMADA 2 — app composition root for the PLAY Agenda **mutation** surface.
///
/// Reuses the exact production flow the Agenda screen uses:
/// `AgendaBlocksNotifier.addBlock` to write and `AgendaBlockRepository.listAll`
/// to verify. No second persistence mechanism, no duplicated validation — the
/// notifier still runs `AgendaBlockValidator` and assigns the id.
///
/// PLAY widgets receive only [PlayAgendaActionPort] via constructor injection,
/// so the assistant stack never depends on `app/providers`.
final playAgendaActionPortProvider = Provider<PlayAgendaActionPort>((ref) {
  final repository = ref.watch(agendaBlockRepositoryProvider);
  final planner = LocalAgendaActionPlanner(
    ref.watch(playAgendaToolsProvider),
    writer: LocalAgendaEventWriter(
      write: (draft) => ref.read(agendaBlocksProvider.notifier).addBlock(draft),
      readAll: repository.listAll,
    ),
  );
  return planner;
});
