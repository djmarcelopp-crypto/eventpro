import 'proposal_checklist.dart';
import 'proposal_context.dart';
import 'proposal_opportunity.dart';
import 'proposal_pending_item.dart';
import 'proposal_readiness.dart';
import 'proposal_risk.dart';
import 'proposal_suggestion.dart';
import 'proposal_summary.dart';

/// FEATURE-004 — consolidated proposal snapshot (in-memory, read-only).
class ProposalSnapshot {
  const ProposalSnapshot({
    required this.context,
    required this.checklist,
    required this.pendingItems,
    required this.risks,
    required this.opportunities,
    required this.suggestions,
    required this.readiness,
    required this.summary,
    required this.generatedAt,
  });

  final ProposalContext context;
  final ProposalChecklist checklist;
  final List<ProposalPendingItem> pendingItems;
  final List<ProposalRisk> risks;
  final List<ProposalOpportunity> opportunities;
  final List<ProposalSuggestion> suggestions;
  final ProposalReadiness readiness;
  final ProposalSummary summary;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'context': context.toDeterministicMap(),
    'checklist': checklist.toDeterministicMap(),
    'pendingItems': pendingItems.length,
    'risks': risks.length,
    'opportunities': opportunities.length,
    'suggestions': suggestions.length,
    'readiness': readiness.toDeterministicMap(),
    'summary': summary.toDeterministicMap(),
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'createsQuote': false,
    'createsContract': false,
    'sendsProposal': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}
