import 'proposal_stage.dart';

/// FEATURE-004 — extracted proposal context (read-only; never invents values).
class ProposalContext {
  const ProposalContext({
    required this.stage,
    required this.source,
    required this.createdAt,
    this.client,
    this.event,
    this.venue,
    this.date,
    this.time,
    this.structure,
    this.power,
    this.setup,
    this.equipment,
    this.team,
    this.audience,
    this.owner,
    this.notes,
    this.correlationId,
    this.sessionId,
    this.confidence = 0,
  });

  final ProposalStage stage;
  final String? client;
  final String? event;
  final String? venue;
  final String? date;
  final String? time;
  final String? structure;
  final String? power;
  final String? setup;
  final String? equipment;
  final String? team;
  final String? audience;
  final String? owner;
  final String? notes;
  final String source;
  final DateTime createdAt;
  final String? correlationId;
  final String? sessionId;
  final double confidence;

  bool _filled(String? v) => v != null && v.trim().isNotEmpty;

  int get knownFieldCount {
    var n = 0;
    if (_filled(client)) n++;
    if (_filled(event)) n++;
    if (_filled(venue)) n++;
    if (_filled(date)) n++;
    if (_filled(time)) n++;
    if (_filled(structure)) n++;
    if (_filled(power)) n++;
    if (_filled(setup)) n++;
    if (_filled(equipment)) n++;
    if (_filled(team)) n++;
    if (_filled(audience)) n++;
    if (_filled(owner)) n++;
    return n;
  }

  Map<String, Object?> toDeterministicMap() => {
    'stage': stage.labelPt,
    'client': client,
    'event': event,
    'venue': venue,
    'date': date,
    'time': time,
    'structure': structure,
    'power': power,
    'setup': setup,
    'equipment': equipment,
    'team': team,
    'audience': audience,
    'owner': owner,
    'notes': notes,
    'source': source,
    'confidence': confidence,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'correlationId': correlationId,
    'sessionId': sessionId,
    'executes': false,
    'persists': false,
    'createsQuote': false,
    'createsContract': false,
    'altersErp': false,
  };
}
