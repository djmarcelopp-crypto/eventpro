// CP-14 — presentation view-models (UI contracts over existing domain).

class ConversationViewModel {
  const ConversationViewModel({
    this.messages = const [],
    this.suggestions = const [],
    this.sessionLabel = '',
    this.typing = false,
    this.enabled = false,
  });

  final List<ConversationMessageVm> messages;
  final List<String> suggestions;
  final String sessionLabel;
  final bool typing;
  final bool enabled;
}

class ConversationMessageVm {
  const ConversationMessageVm({required this.role, required this.text});

  final String role;
  final String text;

  bool get isUser => role == 'user';
}

class BriefViewModel {
  const BriefViewModel({
    this.headline = '',
    this.sections = const [],
    this.recommendations = const [],
    this.overallPriority = 'normal',
    this.enabled = false,
  });

  final String headline;
  final List<BriefSectionVm> sections;
  final List<String> recommendations;
  final String overallPriority;
  final bool enabled;
}

class BriefSectionVm {
  const BriefSectionVm({
    required this.title,
    required this.summary,
    required this.priority,
  });

  final String title;
  final String summary;
  final String priority;
}

class AlertViewModel {
  const AlertViewModel({this.alerts = const [], this.enabled = false});

  final List<AlertItemVm> alerts;
  final bool enabled;

  List<AlertItemVm> get critical =>
      alerts.where((a) => a.severity == 'critical').toList();
}

class AlertItemVm {
  const AlertItemVm({
    required this.title,
    required this.message,
    required this.severity,
    this.suggestedAction,
  });

  final String title;
  final String message;
  final String severity;
  final String? suggestedAction;
}

class ExplanationViewModel {
  const ExplanationViewModel({
    this.summary = '',
    this.reasons = const [],
    this.evidence = const [],
    this.confidence = 'LOW',
    this.expectedImpact = '',
    this.insufficientEvidence = false,
    this.enabled = false,
  });

  final String summary;
  final List<String> reasons;
  final List<EvidenceItemVm> evidence;
  final String confidence;
  final String expectedImpact;
  final bool insufficientEvidence;
  final bool enabled;
}

class EvidenceItemVm {
  const EvidenceItemVm({
    required this.source,
    required this.field,
    required this.value,
  });

  final String source;
  final String field;
  final String value;
}

class PatternViewModel {
  const PatternViewModel({
    this.patterns = const [],
    this.notes = const [],
    this.enabled = false,
  });

  final List<PatternItemVm> patterns;
  final List<String> notes;
  final bool enabled;
}

class PatternItemVm {
  const PatternItemVm({
    required this.description,
    required this.count,
    required this.frequency,
    required this.firstOccurrence,
    required this.lastOccurrence,
    this.kind = '',
  });

  final String description;
  final int count;
  final String frequency;
  final String firstOccurrence;
  final String lastOccurrence;
  final String kind;
}

class HealthViewModel {
  const HealthViewModel({
    this.overall = 'unknown',
    this.components = const [],
    this.performanceSummary = '',
    this.reliabilitySummary = '',
    this.enabled = false,
  });

  final String overall;
  final List<HealthComponentVm> components;
  final String performanceSummary;
  final String reliabilitySummary;
  final bool enabled;
}

class HealthComponentVm {
  const HealthComponentVm({required this.name, required this.status});

  final String name;
  final String status;
}

class OverviewViewModel {
  const OverviewViewModel({
    this.executiveSummary = '',
    this.criticalAlertsCount = 0,
    this.primaryRecommendation = '',
    this.healthSummary = '',
    this.sessionLabel = '',
    this.recentPatterns = '',
  });

  final String executiveSummary;
  final int criticalAlertsCount;
  final String primaryRecommendation;
  final String healthSummary;
  final String sessionLabel;
  final String recentPatterns;
}
