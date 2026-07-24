import 'context_entity.dart';
import 'context_history.dart';
import 'session_context.dart';

/// FEATURE-011 — conversational view of session memory (session-scoped only).
class ConversationContext {
  const ConversationContext({required this.session, required this.history});

  final SessionContext session;
  final ContextHistory history;

  List<ContextEntity> get entities => session.entities;

  Map<String, Object?> toDeterministicMap() => {
    'session': session.toDeterministicMap(),
    'history': history.toDeterministicMap(),
    'entityCount': entities.length,
    'crossSession': false,
    'persists': false,
  };
}
