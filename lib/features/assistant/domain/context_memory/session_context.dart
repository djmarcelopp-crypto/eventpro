import 'context_entity.dart';

/// FEATURE-011 — active session slots (in-memory only; never persisted).
class SessionContext {
  const SessionContext({
    required this.sessionId,
    required this.updatedAt,
    this.currentEvent,
    this.currentClient,
    this.currentProposal,
    this.currentTeam,
    this.mainSubject,
    this.active = true,
  });

  final String sessionId;
  final DateTime updatedAt;
  final ContextEntity? currentEvent;
  final ContextEntity? currentClient;
  final ContextEntity? currentProposal;
  final ContextEntity? currentTeam;
  final String? mainSubject;
  final bool active;

  SessionContext copyWith({
    DateTime? updatedAt,
    ContextEntity? currentEvent,
    ContextEntity? currentClient,
    ContextEntity? currentProposal,
    ContextEntity? currentTeam,
    String? mainSubject,
    bool? active,
    bool clearEvent = false,
    bool clearClient = false,
    bool clearProposal = false,
    bool clearTeam = false,
    bool clearSubject = false,
  }) {
    return SessionContext(
      sessionId: sessionId,
      updatedAt: updatedAt ?? this.updatedAt,
      currentEvent: clearEvent ? null : (currentEvent ?? this.currentEvent),
      currentClient: clearClient ? null : (currentClient ?? this.currentClient),
      currentProposal: clearProposal
          ? null
          : (currentProposal ?? this.currentProposal),
      currentTeam: clearTeam ? null : (currentTeam ?? this.currentTeam),
      mainSubject: clearSubject ? null : (mainSubject ?? this.mainSubject),
      active: active ?? this.active,
    );
  }

  List<ContextEntity> get entities {
    return [?currentEvent, ?currentClient, ?currentProposal, ?currentTeam];
  }

  Map<String, Object?> toDeterministicMap() => {
    'sessionId': sessionId,
    'active': active,
    'hasEvent': currentEvent != null,
    'hasClient': currentClient != null,
    'hasProposal': currentProposal != null,
    'hasTeam': currentTeam != null,
    'hasSubject': mainSubject != null,
    'persists': false,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}
