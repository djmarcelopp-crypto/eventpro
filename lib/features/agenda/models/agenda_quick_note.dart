/// Nota rápida vinculada a um dia/compromisso da Agenda (PLAY 024 §4/§5).
///
/// Diferente de um [AgendaBlock] e de um [AgendaOccupancy], uma nota rápida
/// **não** cria evento: é um lembrete operacional que pertence a um dia
/// ([dayKey]) e, opcionalmente, a um compromisso específico ([occupancyId]).
/// Só aparece no painel de detalhes.
class AgendaQuickNote {
  const AgendaQuickNote({
    required this.id,
    required this.dayKey,
    required this.noteText,
    required this.done,
    required this.createdAt,
    this.occupancyId,
  });

  final String id;

  /// Dia civil ISO `YYYY-MM-DD` ao qual a nota pertence.
  final String dayKey;

  /// `AgendaOccupancy.id` estável do compromisso, quando a nota foi criada a
  /// partir do painel de detalhes (§4). Nulo para notas de dia criadas pela
  /// IA (§5).
  final String? occupancyId;

  /// Conteúdo da nota rápida.
  final String noteText;

  /// True quando marcada como concluída.
  final bool done;

  final DateTime createdAt;

  AgendaQuickNote copyWith({bool? done}) {
    return AgendaQuickNote(
      id: id,
      dayKey: dayKey,
      occupancyId: occupancyId,
      noteText: noteText,
      done: done ?? this.done,
      createdAt: createdAt,
    );
  }
}
