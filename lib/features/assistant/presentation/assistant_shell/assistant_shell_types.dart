/// Assistant Experience Shell (INT-023) — presentation only, no new business logic.
library;

/// CP-3 — shell lifecycle / panel status.
enum AssistantShellStatus {
  initial,
  loading,
  ready,
  partial,
  empty,
  error,
  unavailable,
}

/// CP-4 — sidebar navigation sections.
enum AssistantShellSection {
  overview,
  conversation,
  play,
  operational,
  commercial,
  proposal,
  lifecycle,
  today,
  preparation,
  executive,
  multimodal,
  dailyBrief,
  monitoring,
  explanations,
  patterns,
  health,
}

extension AssistantShellSectionLabel on AssistantShellSection {
  String get labelPt => switch (this) {
    AssistantShellSection.overview => 'Overview',
    AssistantShellSection.conversation => 'Conversation',
    AssistantShellSection.play => 'DJ PRO AI',
    AssistantShellSection.operational => 'Operational',
    AssistantShellSection.commercial => 'Commercial',
    AssistantShellSection.proposal => 'Proposal Copilot',
    AssistantShellSection.lifecycle => 'Lifecycle',
    AssistantShellSection.today => 'Hoje',
    AssistantShellSection.preparation => 'Preparação',
    AssistantShellSection.executive => 'Executive',
    AssistantShellSection.multimodal => 'Multimodal',
    AssistantShellSection.dailyBrief => 'Daily Brief',
    AssistantShellSection.monitoring => 'Monitoring',
    AssistantShellSection.explanations => 'Explanations',
    AssistantShellSection.patterns => 'Patterns',
    AssistantShellSection.health => 'Health',
  };

  String get semanticsLabel => 'Seção $labelPt';
}
