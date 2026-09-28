import 'context_entity.dart';
import 'context_entity_kind.dart';
import 'context_history.dart';
import 'context_memory_resolver.dart';
import 'context_resolution.dart';
import 'context_resolution_status.dart';
import 'conversation_context.dart';
import 'session_context.dart';

/// FEATURE-011 — in-memory session engine (never persists / never invents).
class LocalContextMemoryEngine {
  LocalContextMemoryEngine({
    DateTime Function()? clock,
    LocalContextMemoryResolver? resolver,
  }) : _clock = clock ?? DateTime.now,
       _resolver = resolver ?? const LocalContextMemoryResolver();

  final DateTime Function() _clock;
  final LocalContextMemoryResolver _resolver;

  SessionContext? _session;
  ContextHistory _history = const ContextHistory();
  var _createdOnce = false;

  SessionContext? get session => _session;
  ContextHistory get history => _history;
  bool get hasSession => _session != null && _session!.active;

  ConversationContext snapshot() {
    final s =
        _session ??
        SessionContext(
          sessionId: 'none',
          updatedAt: _clock().toUtc(),
          active: false,
        );
    return ConversationContext(session: s, history: _history);
  }

  /// Ensures an active session exists. Returns true if newly created.
  bool ensureSession(String sessionId) {
    if (_session != null && _session!.active) {
      return false;
    }
    _session = SessionContext(
      sessionId: sessionId,
      updatedAt: _clock().toUtc(),
      active: true,
    );
    _history = const ContextHistory();
    _createdOnce = true;
    return true;
  }

  bool get wasJustCreated => _createdOnce;

  void acknowledgeCreated() => _createdOnce = false;

  /// Detects explicit subject-change / reset phrases.
  bool looksLikeSubjectChange(String sourceText) {
    final folded = sourceText.toLowerCase();
    return folded.contains('mudando de assunto') ||
        folded.contains('mudança de assunto') ||
        folded.contains('mudanca de assunto') ||
        folded.contains('outro assunto') ||
        folded.contains('nova sessão') ||
        folded.contains('nova sessao') ||
        folded.contains('vamos falar de outra') ||
        folded.contains('trocar de evento') ||
        folded.contains('resetar contexto') ||
        folded.contains('limpar contexto') ||
        folded.contains('esquecer o contexto');
  }

  /// Expires active context (subject change or new session policy).
  bool expire({String reason = 'expired'}) {
    if (_session == null || !_session!.active) return false;
    _session = _session!.copyWith(
      updatedAt: _clock().toUtc(),
      active: false,
      clearEvent: true,
      clearClient: true,
      clearProposal: true,
      clearTeam: true,
      clearSubject: true,
    );
    _history = const ContextHistory();
    return true;
  }

  /// Manual clear — same as expire for session-only memory.
  bool clear() => expire(reason: 'cleared');

  void observeTurn({
    required String sourceText,
    required Map<String, Object?> proposedFields,
    String? intentTypeName,
  }) {
    if (_session == null || !_session!.active) return;
    final now = _clock().toUtc();
    var next = _session!;

    ContextEntity? fromField(
      ContextEntityKind kind,
      String key,
      String idPrefix,
    ) {
      final raw = proposedFields[key];
      if (raw is! String) return null;
      final label = raw.trim();
      if (label.isEmpty) return null;
      return ContextEntity(
        id: '$idPrefix-${label.toLowerCase().replaceAll(' ', '-')}',
        kind: kind,
        label: label,
        relatedEventLabel: kind == ContextEntityKind.team
            ? next.currentEvent?.label
            : null,
      );
    }

    final event =
        fromField(ContextEntityKind.event, 'event', 'evt') ??
        _parseLabeled(sourceText, const ['evento'], ContextEntityKind.event);
    final client =
        fromField(ContextEntityKind.client, 'client', 'cli') ??
        _parseLabeled(sourceText, const ['cliente'], ContextEntityKind.client);
    final proposal =
        fromField(ContextEntityKind.proposal, 'proposal', 'prop') ??
        _parseLabeled(sourceText, const [
          'proposta',
        ], ContextEntityKind.proposal);
    var team = fromField(ContextEntityKind.team, 'team', 'team');
    team ??= _parseLabeled(sourceText, const [
      'equipe',
      'time',
    ], ContextEntityKind.team);
    if (team != null && next.currentEvent != null) {
      team = ContextEntity(
        id: team.id,
        kind: team.kind,
        label: team.label,
        relatedEventLabel: next.currentEvent!.label,
      );
    }

    String? subject = next.mainSubject;
    if (event != null) {
      subject = 'Evento ${event.label}';
    } else if (client != null && subject == null) {
      subject = 'Cliente ${client.label}';
    }

    next = next.copyWith(
      updatedAt: now,
      currentEvent: event,
      currentClient: client,
      currentProposal: proposal,
      currentTeam: team != null && event != null
          ? ContextEntity(
              id: team.id,
              kind: team.kind,
              label: team.label,
              relatedEventLabel: event.label,
            )
          : team,
      mainSubject: subject,
    );
    // Fix related event on team when event already existed
    if (team != null && next.currentEvent != null && event == null) {
      next = next.copyWith(
        updatedAt: now,
        currentTeam: ContextEntity(
          id: team.id,
          kind: team.kind,
          label: team.label,
          relatedEventLabel: next.currentEvent!.label,
        ),
      );
    }

    _session = next;
    _history = _history.append(intent: intentTypeName, subject: subject);
  }

  void recordModules(List<String> moduleIds) {
    if (moduleIds.isEmpty) return;
    _history = _history.append(modules: moduleIds);
  }

  ContextResolution resolve(String sourceText) {
    if (_session == null || !_session!.active) {
      return const ContextResolution(
        status: ContextResolutionStatus.insufficient,
        reason: 'Sem sessão de contexto ativa',
      );
    }
    return _resolver.resolve(sourceText: sourceText, session: _session!);
  }

  static const Set<String> _contextStopwords = {
    'o',
    'a',
    'os',
    'as',
    'um',
    'uma',
    'uns',
    'umas',
    'do',
    'da',
    'dos',
    'das',
    'de',
    'no',
    'na',
    'nos',
    'nas',
    'em',
    'para',
    'pro',
    'pra',
    'com',
    'sem',
    'por',
    'sobre',
    'entre',
    'ate',
    'até',
    'e',
    'ou',
    'se',
  };

  ContextEntity? _parseLabeled(
    String text,
    List<String> labels,
    ContextEntityKind kind,
  ) {
    for (final label in labels) {
      final re = RegExp('$label\\s*[:=]\\s*([^;\\n,.]+)', caseSensitive: false);
      final m = re.firstMatch(text);
      final v = m?.group(1)?.trim();
      if (v != null &&
          v.isNotEmpty &&
          !_contextStopwords.contains(v.toLowerCase())) {
        return ContextEntity(
          id: '${kind.name}-${v.toLowerCase().replaceAll(' ', '-')}',
          kind: kind,
          label: v,
        );
      }
      // "Evento Alpha" / "Cliente Beta" without colon
      final re2 = RegExp(
        '$label\\s+([A-Za-zÀ-ú0-9][\\wÀ-ú0-9\\-]*)',
        caseSensitive: false,
      );
      final m2 = re2.firstMatch(text);
      final v2 = m2?.group(1)?.trim();
      if (v2 != null &&
          v2.isNotEmpty &&
          !_contextStopwords.contains(v2.toLowerCase())) {
        return ContextEntity(
          id: '${kind.name}-${v2.toLowerCase()}',
          kind: kind,
          label: v2,
        );
      }
    }
    return null;
  }
}
