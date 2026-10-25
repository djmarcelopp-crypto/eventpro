/// PLAY Agenda tools — declarative identifiers of the read-only tools the
/// DJ PRO AI uses to consult the real Agenda of the OPPER PRO.
///
/// Never derived from user text: the id is chosen by the deterministic planner
/// (C3) and executed by the tool port. The tool layer never mutates the ERP.
library;

enum PlayAgendaToolId {
  /// Events overlapping a single civil day.
  getEventsByDate,

  /// Events overlapping an inclusive civil-day range.
  getEventsByDateRange,

  /// Locate one event by title / term (optionally inside a window).
  findEvent,

  /// Details of one identified event.
  getEventDetails,

  /// Free/busy analysis for a day or an explicit time period.
  checkAvailability,

  /// Overlapping occupancies inside a day or an explicit time period.
  checkConflicts;

  String get wireName => switch (this) {
    PlayAgendaToolId.getEventsByDate => 'getEventsByDate',
    PlayAgendaToolId.getEventsByDateRange => 'getEventsByDateRange',
    PlayAgendaToolId.findEvent => 'findEvent',
    PlayAgendaToolId.getEventDetails => 'getEventDetails',
    PlayAgendaToolId.checkAvailability => 'checkAvailability',
    PlayAgendaToolId.checkConflicts => 'checkConflicts',
  };

  bool get isAnalysis =>
      this == PlayAgendaToolId.checkAvailability ||
      this == PlayAgendaToolId.checkConflicts;

  Map<String, Object?> toDeterministicMap() => {
    'tool': wireName,
    'analysis': isAnalysis,
    'readOnly': true,
  };
}

/// Outcome of one agenda tool call.
enum PlayAgendaToolStatus {
  /// The tool ran and found at least one record (or a positive analysis).
  found,

  /// The tool ran correctly and found nothing.
  empty,

  /// The tool could not identify its target (missing/ambiguous parameters).
  needsClarification,

  /// The tool ran but the underlying read failed.
  failed,
}
