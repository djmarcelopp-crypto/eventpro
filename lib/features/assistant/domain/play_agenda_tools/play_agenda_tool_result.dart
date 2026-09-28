import 'play_agenda_tool_id.dart';

/// PLAY Agenda tool record — one allowlisted occupancy fact.
///
/// Uses the exact same attribute keys as `AgendaAssistantReadAdapter`, so a
/// record read through a tool and a record read through the C2 adapter are
/// interchangeable for synthesis, history and follow-ups. Never exposes ids.
class PlayAgendaToolRecord {
  const PlayAgendaToolRecord({
    required this.displayName,
    this.attributes = const {},
  });

  final String displayName;
  final Map<String, String> attributes;

  String? get startIso => attributes['startIso'];
  String? get endIso => attributes['endIso'];
  String? get venue => attributes['venue'];

  DateTime? get start => _parse(startIso);
  DateTime? get end => _parse(endIso);

  static DateTime? _parse(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    return DateTime.tryParse(iso.trim());
  }

  Map<String, Object?> toDeterministicMap() {
    final keys = attributes.keys.toList()..sort();
    return {
      'displayName': displayName,
      'attributes': {for (final k in keys) k: attributes[k]},
    };
  }
}

/// Availability outcome of [PlayAgendaToolId.checkAvailability].
class PlayAgendaAvailabilityFacts {
  const PlayAgendaAvailabilityFacts({
    required this.status,
    this.freeIntervals = const [],
    this.occupancyCount = 0,
  });

  /// `free`, `busy` or `partial` — mirrors `AgendaAvailabilityStatus`.
  final String status;

  /// Free windows inside the queried interval, already formatted `HH:mm-HH:mm`.
  final List<PlayAgendaFreeWindow> freeIntervals;

  final int occupancyCount;

  bool get isFree => status == 'free';
  bool get isBusy => status == 'busy';
  bool get isPartial => status == 'partial';

  Map<String, Object?> toDeterministicMap() => {
    'status': status,
    'occupancyCount': occupancyCount,
    'freeIntervals': freeIntervals.map((f) => f.toDeterministicMap()).toList(),
  };
}

/// One free window inside the queried interval.
class PlayAgendaFreeWindow {
  const PlayAgendaFreeWindow({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  Map<String, Object?> toDeterministicMap() => {
    'startMinutes': start.hour * 60 + start.minute,
    'endMinutes': end.hour * 60 + end.minute,
  };
}

/// One overlapping pair of occupancies inside the queried interval.
class PlayAgendaConflictFact {
  const PlayAgendaConflictFact({
    required this.firstTitle,
    required this.secondTitle,
    required this.overlapStart,
  });

  final String firstTitle;
  final String secondTitle;
  final DateTime overlapStart;

  Map<String, Object?> toDeterministicMap() => {
    'firstLength': firstTitle.length,
    'secondLength': secondTitle.length,
    'overlapStart': overlapStart.toIso8601String(),
  };
}

/// Result of one agenda tool call. Facts only — never a side effect.
class PlayAgendaToolResult {
  const PlayAgendaToolResult({
    required this.toolId,
    required this.status,
    this.records = const [],
    this.availability,
    this.conflicts = const [],
    this.totalMatched = 0,
    this.warnings = const [],
    this.failureMessage,
  });

  const PlayAgendaToolResult.empty(this.toolId)
    : status = PlayAgendaToolStatus.empty,
      records = const [],
      availability = null,
      conflicts = const [],
      totalMatched = 0,
      warnings = const [],
      failureMessage = null;

  const PlayAgendaToolResult.needsClarification(this.toolId, {this.failureMessage})
    : status = PlayAgendaToolStatus.needsClarification,
      records = const [],
      availability = null,
      conflicts = const [],
      totalMatched = 0,
      warnings = const [];

  factory PlayAgendaToolResult.failed(
    PlayAgendaToolId toolId, {
    required String message,
  }) {
    return PlayAgendaToolResult(
      toolId: toolId,
      status: PlayAgendaToolStatus.failed,
      failureMessage: message,
    );
  }

  final PlayAgendaToolId toolId;
  final PlayAgendaToolStatus status;
  final List<PlayAgendaToolRecord> records;
  final PlayAgendaAvailabilityFacts? availability;
  final List<PlayAgendaConflictFact> conflicts;
  final int totalMatched;
  final List<String> warnings;
  final String? failureMessage;

  bool get hasRecords => records.isNotEmpty;
  bool get isFailure => status == PlayAgendaToolStatus.failed;

  Map<String, Object?> toDeterministicMap() => {
    'toolId': toolId.wireName,
    'status': status.name,
    'totalMatched': totalMatched,
    'recordCount': records.length,
    'conflictCount': conflicts.length,
    'availability': availability?.toDeterministicMap(),
    'warnings': warnings,
    'failureMessage': failureMessage,
    'altersErp': false,
  };
}
