import 'proposal_pending_item.dart';
import 'proposal_readiness.dart';
import 'proposal_stage.dart';

/// FEATURE-004 — human-readable proposal summary (read-only).
class ProposalSummary {
  const ProposalSummary({
    required this.headline,
    required this.stage,
    required this.readinessScore,
    required this.pendingCount,
    required this.riskCount,
    required this.opportunityCount,
    required this.suggestionCount,
    required this.readyForProposal,
    this.client,
    this.event,
    this.nextFocus,
  });

  final String headline;
  final ProposalStage stage;
  final int readinessScore;
  final int pendingCount;
  final int riskCount;
  final int opportunityCount;
  final int suggestionCount;
  final bool readyForProposal;
  final String? client;
  final String? event;
  final String? nextFocus;

  factory ProposalSummary.fromParts({
    required ProposalStage stage,
    required ProposalReadiness readiness,
    required List<ProposalPendingItem> pending,
    required int riskCount,
    required int opportunityCount,
    required int suggestionCount,
    String? client,
    String? event,
  }) {
    final ready = readiness.score >= 75 && pending.isEmpty;
    final headline = ready
        ? 'Informações suficientes para montar a proposta (sem envio automático).'
        : pending.isEmpty
        ? 'Há pontos de atenção antes de montar a proposta.'
        : 'Há pendências que impedem uma proposta completa.';
    final next = pending.isNotEmpty
        ? pending.first.message
        : (ready
              ? 'Revisar checklist e montar a proposta manualmente.'
              : 'Completar dados críticos do evento.');
    return ProposalSummary(
      headline: headline,
      stage: stage,
      readinessScore: readiness.score,
      pendingCount: pending.length,
      riskCount: riskCount,
      opportunityCount: opportunityCount,
      suggestionCount: suggestionCount,
      readyForProposal: ready,
      client: client,
      event: event,
      nextFocus: next,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'headline': headline,
    'stage': stage.labelPt,
    'readinessScore': readinessScore,
    'pendingCount': pendingCount,
    'riskCount': riskCount,
    'opportunityCount': opportunityCount,
    'suggestionCount': suggestionCount,
    'readyForProposal': readyForProposal,
    'client': client,
    'event': event,
    'nextFocus': nextFocus,
    'createsQuote': false,
    'sendsProposal': false,
    'altersErp': false,
  };
}
