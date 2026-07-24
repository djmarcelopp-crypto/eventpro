/// FEATURE-001 CP-02 — extracted commercial context (read-only; never executes).
class CommercialContext {
  const CommercialContext({
    required this.confidence,
    required this.source,
    required this.createdAt,
    this.client,
    this.event,
    this.city,
    this.venue,
    this.date,
    this.time,
    this.audience,
    this.eventType,
    this.owner,
    this.notes,
    this.correlationId,
    this.sessionId,
    this.workflowId,
  });

  final String? client;
  final String? event;
  final String? city;
  final String? venue;
  final String? date;
  final String? time;
  final String? audience;
  final String? eventType;
  final String? owner;
  final String? notes;
  final double confidence;
  final String source;
  final DateTime createdAt;
  final String? correlationId;
  final String? sessionId;
  final String? workflowId;

  int get missingFieldCount {
    var n = 0;
    if (client == null || client!.trim().isEmpty) n++;
    if (event == null || event!.trim().isEmpty) n++;
    if (city == null || city!.trim().isEmpty) n++;
    if (venue == null || venue!.trim().isEmpty) n++;
    if (date == null || date!.trim().isEmpty) n++;
    if (time == null || time!.trim().isEmpty) n++;
    if (audience == null || audience!.trim().isEmpty) n++;
    if (eventType == null || eventType!.trim().isEmpty) n++;
    return n;
  }

  Map<String, Object?> toDeterministicMap() => {
    'client': client,
    'event': event,
    'city': city,
    'venue': venue,
    'date': date,
    'time': time,
    'audience': audience,
    'eventType': eventType,
    'owner': owner,
    'notes': notes,
    'confidence': confidence,
    'source': source,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'correlationId': correlationId,
    'sessionId': sessionId,
    'workflowId': workflowId,
    'executes': false,
    'persists': false,
    'createsDraft': false,
    'altersErp': false,
  };
}
