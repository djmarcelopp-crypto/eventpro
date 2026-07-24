import 'draft_summary.dart';
import 'draft_types.dart';
import 'draft_validation.dart';

/// CP-1 — proposed ERP mutation held as a draft (never auto-executed).
class DraftAction {
  const DraftAction({
    required this.id,
    required this.type,
    required this.status,
    required this.createdAt,
    required this.channel,
    required this.proposedFields,
    required this.baselineFields,
    required this.newFields,
    required this.changedFields,
    required this.missingRequiredFields,
    required this.validation,
    required this.summary,
    this.confirmationRequired = true,
    this.safeActionHandoff = false,
    this.sourceText = '',
  });

  final String id;
  final DraftType type;
  final DraftStatus status;
  final DateTime createdAt;
  final DraftInputChannel channel;
  final Map<String, Object?> proposedFields;
  final Map<String, Object?> baselineFields;
  final Map<String, Object?> newFields;
  final Map<String, Object?> changedFields;
  final List<String> missingRequiredFields;
  final DraftValidationResult validation;
  final DraftSummary summary;
  final bool confirmationRequired;
  final bool safeActionHandoff;
  final String sourceText;

  DraftPreview get preview => DraftPreview(
    draftId: id,
    type: type,
    newFields: newFields,
    changedFields: changedFields,
    missingRequiredFields: missingRequiredFields,
    validation: validation,
  );

  DraftAction copyWith({
    DraftStatus? status,
    DraftValidationResult? validation,
    DraftSummary? summary,
    bool? confirmationRequired,
    bool? safeActionHandoff,
    List<String>? missingRequiredFields,
  }) {
    return DraftAction(
      id: id,
      type: type,
      status: status ?? this.status,
      createdAt: createdAt,
      channel: channel,
      proposedFields: proposedFields,
      baselineFields: baselineFields,
      newFields: newFields,
      changedFields: changedFields,
      missingRequiredFields:
          missingRequiredFields ?? this.missingRequiredFields,
      validation: validation ?? this.validation,
      summary: summary ?? this.summary,
      confirmationRequired: confirmationRequired ?? this.confirmationRequired,
      safeActionHandoff: safeActionHandoff ?? this.safeActionHandoff,
      sourceText: sourceText,
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.name,
    'status': status.name,
    'channel': channel.name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'newFields': newFields,
    'changedFields': changedFields,
    'missingRequiredFields': missingRequiredFields,
    'validation': validation.toDeterministicMap(),
    'summary': summary.toDeterministicMap(),
    'confirmationRequired': confirmationRequired,
    'safeActionHandoff': safeActionHandoff,
    'executes': false,
    'persists': false,
  };
}

/// Input for [LocalDraftBuilder] (conversation/chat now; others future).
class DraftBuildRequest {
  const DraftBuildRequest({
    required this.channel,
    this.type,
    this.sourceText = '',
    this.proposedFields = const {},
    this.baselineFields = const {},
    this.draftId,
  });

  final DraftInputChannel channel;
  final DraftType? type;
  final String sourceText;
  final Map<String, Object?> proposedFields;
  final Map<String, Object?> baselineFields;
  final String? draftId;
}
