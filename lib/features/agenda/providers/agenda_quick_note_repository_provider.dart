import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/features/agenda/data/repositories/agenda_quick_note_repository.dart';
import 'package:eventpro/features/agenda/data/repositories/drift_agenda_quick_note_repository.dart';

final agendaQuickNoteRepositoryProvider =
    Provider<AgendaQuickNoteRepository>((ref) {
      final database = ref.watch(appDatabaseProvider);
      return DriftAgendaQuickNoteRepository(database);
    });
