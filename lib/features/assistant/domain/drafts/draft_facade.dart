import 'draft_action.dart';
import 'draft_builder.dart';
import 'draft_observation.dart';
import 'draft_summary.dart';
import 'draft_types.dart';
import 'draft_validation.dart';

/// CP-6 — confirmation handoff metadata toward Safe Action (never executes).
class DraftConfirmationHandoff {
  const DraftConfirmationHandoff({
    required this.draftId,
    required this.confirmationRequired,
    required this.safeActionReady,
    required this.message,
  });

  final String draftId;
  final bool confirmationRequired;
  final bool safeActionReady;
  final String message;

  Map<String, Object?> toDeterministicMap() => {
    'draftId': draftId,
    'confirmationRequired': confirmationRequired,
    'safeActionReady': safeActionReady,
    'message': message,
    'executes': false,
    'next': 'SafeAction.requestConfirmation',
  };
}

/// Facade for INT-024 draft actions — propose / preview / validate / confirm gate.
class LocalDraftActionFacade {
  LocalDraftActionFacade({
    DraftBuilder? builder,
    DraftObserver? observer,
    DateTime Function()? clock,
    this.canCreateDraftActions = false,
  }) : _builder = builder ?? const LocalDraftBuilder(),
       _observer = observer ?? const NoopDraftObserver(),
       _clock = clock ?? DateTime.now;

  final bool canCreateDraftActions;
  final DraftBuilder _builder;
  final DraftObserver _observer;
  final DateTime Function() _clock;
  final Map<String, DraftAction> _pending = {};

  DraftAction createDraft(DraftBuildRequest request, {String? tool}) {
    final started = _clock().toUtc();
    final draft = _builder.build(request, createdAt: started);
    _pending[draft.id] = draft;
    _observe(draft, started, tool ?? 'assistant.draft');
    return draft;
  }

  DraftPreview preview(String draftId, {String? tool}) {
    final started = _clock().toUtc();
    final draft = _require(draftId);
    final previewed = draft.copyWith(status: DraftStatus.previewed);
    _pending[draftId] = previewed;
    _observe(previewed, started, tool ?? 'assistant.preview');
    return previewed.preview;
  }

  DraftValidationResult validate(String draftId, {String? tool}) {
    final started = _clock().toUtc();
    final draft = _require(draftId);
    final validation = LocalDraftBuilder.validateFields(
      type: draft.type,
      proposed: draft.proposedFields,
    );
    final summary = DraftSummary(
      headline: draft.summary.headline,
      typeLabel: draft.summary.typeLabel,
      fieldCount: draft.proposedFields.length,
      missingCount: validation.missingFields.length,
      validationLabel: validation.severity.labelPt,
      confirmationRequired: true,
    );
    final validated = draft.copyWith(
      status: DraftStatus.validated,
      validation: validation,
      summary: summary,
      missingRequiredFields: validation.missingFields,
    );
    _pending[draftId] = validated;
    _observe(validated, started, tool ?? 'assistant.validateDraft');
    return validation;
  }

  /// CP-6 — gate only: marks awaiting confirmation; does NOT call Safe Action execute.
  DraftConfirmationHandoff requestConfirmation(String draftId, {String? tool}) {
    final started = _clock().toUtc();
    final draft = _require(draftId);
    if (draft.validation.hasError) {
      final handoff = DraftConfirmationHandoff(
        draftId: draftId,
        confirmationRequired: true,
        safeActionReady: false,
        message:
            'Draft com ERROR — corrija campos obrigatórios antes da Safe Action.',
      );
      _observe(draft, started, tool ?? 'assistant.confirmation');
      return handoff;
    }
    final awaiting = draft.copyWith(
      status: DraftStatus.awaitingConfirmation,
      confirmationRequired: true,
      safeActionHandoff: true,
    );
    _pending[draftId] = awaiting;
    _observe(awaiting, started, tool ?? 'assistant.confirmation');
    return DraftConfirmationHandoff(
      draftId: draftId,
      confirmationRequired: true,
      safeActionReady: true,
      message:
          'Confirmação do usuário necessária. Safe Action pode seguir após approve.',
    );
  }

  List<DraftAction> pendingDrafts({String? tool}) {
    final started = _clock().toUtc();
    final list =
        _pending.values
            .where(
              (d) =>
                  d.status != DraftStatus.rejected &&
                  d.status != DraftStatus.expired &&
                  d.status != DraftStatus.confirmed,
            )
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (list.isNotEmpty) {
      _observe(list.last, started, tool ?? 'assistant.pendingDrafts');
    } else {
      _observer.record(
        DraftObservation(
          timestamp: started,
          draftType: 'none',
          validationResult: DraftValidationSeverity.ok.labelPt,
          missingFields: const [],
          confirmationRequired: true,
          durationMs: 0,
          tool: tool ?? 'assistant.pendingDrafts',
        ),
      );
    }
    return List.unmodifiable(list);
  }

  DraftAction? get(String draftId) => _pending[draftId];

  Map<String, Object?> statusMap() => {
    'enabled': canCreateDraftActions,
    'executes': false,
    'persists': false,
    'confirmationRequired': true,
    'usesExternalAi': false,
  };

  DraftAction _require(String draftId) {
    final draft = _pending[draftId];
    if (draft == null) {
      throw StateError('Draft not found: $draftId');
    }
    return draft;
  }

  void _observe(DraftAction draft, DateTime started, String tool) {
    final ended = _clock().toUtc();
    _observer.record(
      DraftObservation(
        timestamp: ended,
        draftType: draft.type.name,
        validationResult: draft.validation.severity.labelPt,
        missingFields: draft.missingRequiredFields,
        confirmationRequired: draft.confirmationRequired,
        durationMs: ended.difference(started).inMilliseconds,
        tool: tool,
      ),
    );
  }
}
