import 'context_entity.dart';
import 'context_entity_kind.dart';
import 'context_reference.dart';
import 'context_resolution.dart';
import 'context_resolution_status.dart';
import 'session_context.dart';

/// FEATURE-011 — resolves short references using known session entities only.
class LocalContextMemoryResolver {
  const LocalContextMemoryResolver();

  /// Detects a contextual reference in [sourceText], if any.
  ContextReference? detectReference(String sourceText) {
    final folded = sourceText.trim().toLowerCase();
    if (folded.isEmpty) return null;

    final teamHints = <RegExp>[
      RegExp(r'\be a equipe\b'),
      RegExp(r'\ba equipe\s*\??\s*$'),
      RegExp(r'\be o time\b'),
      RegExp(r'\bo time\s*\??\s*$'),
      RegExp(r'\bqual a equipe\b'),
      RegExp(r'\bqual é a equipe\b'),
      RegExp(r'\bqual e a equipe\b'),
    ];
    for (final h in teamHints) {
      if (h.hasMatch(folded)) {
        return ContextReference(
          rawPhrase: sourceText.trim(),
          expectedKind: ContextEntityKind.team,
        );
      }
    }

    final eventHints = <RegExp>[
      RegExp(r'\be o evento\b'),
      RegExp(r'\bo evento\s*\??\s*$'),
      RegExp(r'\besse evento\b'),
      RegExp(r'\beste evento\b'),
      RegExp(r'\bqual o evento\b'),
    ];
    for (final h in eventHints) {
      if (h.hasMatch(folded)) {
        return ContextReference(
          rawPhrase: sourceText.trim(),
          expectedKind: ContextEntityKind.event,
        );
      }
    }

    final clientHints = <RegExp>[
      RegExp(r'\be o cliente\b'),
      RegExp(r'\bo cliente\s*\??\s*$'),
      RegExp(r'\besse cliente\b'),
      RegExp(r'\beste cliente\b'),
      RegExp(r'\bqual o cliente\b'),
    ];
    for (final h in clientHints) {
      if (h.hasMatch(folded)) {
        return ContextReference(
          rawPhrase: sourceText.trim(),
          expectedKind: ContextEntityKind.client,
        );
      }
    }

    final proposalHints = <RegExp>[
      RegExp(r'\be a proposta\b'),
      RegExp(r'\ba proposta\s*\??\s*$'),
      RegExp(r'\bessa proposta\b'),
      RegExp(r'\bqual a proposta\b'),
    ];
    for (final h in proposalHints) {
      if (h.hasMatch(folded)) {
        return ContextReference(
          rawPhrase: sourceText.trim(),
          expectedKind: ContextEntityKind.proposal,
        );
      }
    }

    // Very short follow-up without entity keywords → ambiguous subject ref
    if (folded.length <= 24 &&
        (folded.startsWith('e ') ||
            folded.startsWith('e a ') ||
            folded.startsWith('e o ') ||
            folded.endsWith('?'))) {
      return ContextReference(rawPhrase: sourceText.trim());
    }
    return null;
  }

  ContextResolution resolve({
    required String sourceText,
    required SessionContext session,
  }) {
    final reference = detectReference(sourceText);
    if (reference == null) {
      return const ContextResolution(
        status: ContextResolutionStatus.none,
        reason: 'Sem referência contextual',
      );
    }

    final kind = reference.expectedKind;
    if (kind == null) {
      return ContextResolution(
        status: ContextResolutionStatus.ambiguous,
        reference: reference,
        reason: 'Referência ambígua — contexto insuficiente',
      );
    }

    ContextEntity? entity;
    switch (kind) {
      case ContextEntityKind.team:
        entity = session.currentTeam;
        break;
      case ContextEntityKind.event:
        entity = session.currentEvent;
        break;
      case ContextEntityKind.client:
        entity = session.currentClient;
        break;
      case ContextEntityKind.proposal:
        entity = session.currentProposal;
        break;
      case ContextEntityKind.subject:
      case ContextEntityKind.other:
        entity = null;
        break;
    }

    if (entity == null) {
      return ContextResolution(
        status: ContextResolutionStatus.insufficient,
        reference: reference,
        reason: 'Sem ${kind.labelPt.toLowerCase()} no contexto da sessão',
      );
    }

    final enriched = _enrich(kind: kind, entity: entity, session: session);
    return ContextResolution(
      status: ContextResolutionStatus.resolved,
      reference: reference,
      entity: entity,
      enrichedPhrase: enriched,
      reason: 'Resolvido a partir do contexto da sessão',
    );
  }

  String _enrich({
    required ContextEntityKind kind,
    required ContextEntity entity,
    required SessionContext session,
  }) {
    switch (kind) {
      case ContextEntityKind.team:
        final eventLabel =
            entity.relatedEventLabel ?? session.currentEvent?.label;
        if (eventLabel != null && eventLabel.isNotEmpty) {
          return 'Equipe do Evento $eventLabel: ${entity.label}';
        }
        return 'Equipe: ${entity.label}';
      case ContextEntityKind.event:
        return 'Evento: ${entity.label}';
      case ContextEntityKind.client:
        return 'Cliente: ${entity.label}';
      case ContextEntityKind.proposal:
        return 'Proposta: ${entity.label}';
      case ContextEntityKind.subject:
      case ContextEntityKind.other:
        return entity.label;
    }
  }
}
