import 'dart:async';

import '../../assistant/domain/write/assistant_write_adapter.dart';
import '../../assistant/domain/write/assistant_write_transaction.dart';
import '../../assistant/models/assistant_write_adapter_result.dart';
import '../../assistant/models/assistant_write_entity_state.dart';
import '../../assistant/models/assistant_write_failure.dart';
import '../../assistant/models/assistant_write_failure_code.dart';
import '../../assistant/models/assistant_write_idempotency_status.dart';
import '../../assistant/models/assistant_write_operation.dart';
import '../../assistant/models/assistant_write_payload.dart';
import '../../assistant/models/assistant_write_target.dart';
import '../../assistant/models/assistant_write_transaction_status.dart';
import '../models/quote.dart';
import '../models/quote_client_snapshot.dart';
import '../models/quote_client_type.dart';
import '../models/quote_company_snapshot.dart';
import '../models/quote_event_snapshot.dart';
import '../models/quote_line_item.dart';
import '../models/quote_status.dart';
import '../utils/quote_draft_creation_service.dart';
import '../utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'quote_assistant_company_snapshot_port.dart';

/// ERP write adapter for AI-006: create quote draft only.
///
/// Lives in the quotes module and depends on assistant contracts (hexagonal).
/// Calls only [QuoteDraftCreationService] — never DAO/SQL directly.
///
/// ## Frozen issuer (`ORC-2026-0009`)
///
/// The draft must carry the frozen issuer snapshot, otherwise the PDF is
/// silently blocked (`QuotePdfEligibility` requires a non-null
/// `companySnapshot`). The adapter obtains it through
/// [AssistantQuoteCompanySnapshotPort] — the same capture the "Novo orçamento"
/// screen uses — so a draft created by the assistant is exactly as PDF-eligible
/// as one created by hand.
///
/// Behaviour when the port is absent or reports "no profile":
/// the draft is still created (Draft is a safe, editable state) but it is
/// persisted **without** an issuer and the result carries an explicit warning
/// that the PDF remains blocked. Nothing is ever claimed as complete, and no
/// fiscal data is invented.
class QuoteAssistantWriteAdapter implements AssistantWriteAdapter {
  QuoteAssistantWriteAdapter(
    this._service, {
    AssistantQuoteCompanySnapshotPort? companySnapshotPort,
    Duration timeout = const Duration(seconds: 8),
  }) : _companySnapshotPort = companySnapshotPort,
       _timeout = timeout;

  /// Warning surfaced when the draft is created without a frozen issuer.
  static const String missingIssuerWarning =
      'Sem o snapshot da empresa emissora: o PDF permanece bloqueado até '
      'existir um perfil de empresa configurado no momento da emissão.';

  final QuoteDraftCreationService _service;
  final AssistantQuoteCompanySnapshotPort? _companySnapshotPort;
  final Duration _timeout;

  @override
  String get name => 'QuoteAssistantWriteAdapter';

  @override
  bool supports(AssistantWriteTransaction transaction) {
    final payload = transaction.payload;
    return payload.operation == AssistantWriteOperation.create &&
        payload.target == AssistantWriteTarget.quote &&
        payload.requestedState == AssistantWriteEntityState.draft &&
        transaction.idempotencyKey.isValid;
  }

  @override
  Future<AssistantWriteAdapterResult> execute(
    AssistantWriteTransaction transaction,
  ) async {
    if (!supports(transaction)) {
      final failure = _unsupportedFailure(transaction.payload);
      return AssistantWriteAdapterResult.skipped(
        summary: failure.message,
        failure: failure,
      );
    }

    final quoteId = transaction.idempotencyKey.derivedDraftId;
    final timestamp = transaction.context.timestamp;
    QuoteNewDraftCompanySnapshotResult? capturedIssuer;

    try {
      // Freeze the issuer BEFORE persisting: a draft that would be PDF-blocked
      // must never be created silently.
      capturedIssuer = await _captureIssuer(quoteId, timestamp);
      final draft = _toQuoteDraft(transaction, capturedIssuer.snapshot);
      final outcome = await _service.createDraft(draft).timeout(_timeout);

      if (!outcome.success || outcome.quote == null) {
        // Nothing was persisted: release the logo copied for this attempt.
        await _rollbackIssuerLogo(capturedIssuer);
        return AssistantWriteAdapterResult(
          transactionStatus: AssistantWriteTransactionStatus.failed,
          idempotencyStatus: AssistantWriteIdempotencyStatus.firstExecution,
          executed: false,
          mutatedErp: false,
          rollbackAttempted: outcome.rolledBack,
          rollbackSucceeded: outcome.rolledBack,
          failure: AssistantWriteFailure(
            code: AssistantWriteFailureCode.serviceFailure,
            message: outcome.errorMessage ?? 'Falha no serviço de orçamento',
          ),
          summary: outcome.errorMessage ?? 'Falha ao criar rascunho',
        );
      }

      final quote = outcome.quote!;
      if (outcome.idempotentReplay) {
        // The existing draft keeps the issuer it was frozen with; the logo just
        // copied for this attempt is therefore redundant and is released.
        //
        // Except when the copy landed on the very reference the persisted draft
        // keeps (same quoteId + same timestamp): releasing it there would strip
        // the logo out of the surviving draft.
        await _rollbackIssuerLogo(
          capturedIssuer,
          keep: quote.companySnapshot?.logoReference,
        );
      }

      return AssistantWriteAdapterResult(
        transactionStatus: AssistantWriteTransactionStatus.committed,
        idempotencyStatus: outcome.idempotentReplay
            ? AssistantWriteIdempotencyStatus.replayed
            : AssistantWriteIdempotencyStatus.firstExecution,
        executed: true,
        mutatedErp: !outcome.idempotentReplay,
        draftId: quote.id,
        draftNumber: quote.number,
        resultingState: AssistantWriteEntityState.draft,
        summary: outcome.idempotentReplay
            ? 'Rascunho de orçamento já existia (idempotente): ${quote.number}'
            : 'Rascunho de orçamento criado: ${quote.number}',
        // The warning reflects the PERSISTED draft, not this attempt's capture:
        // on an idempotent replay the stored issuer is the authoritative one.
        warnings: [
          'Orçamento em Draft — nenhuma aprovação, envio ou faturamento ocorreu',
          if (quote.companySnapshot == null) missingIssuerWarning,
        ],
      );
    } on TimeoutException {
      // Outcome is uncertain: the draft may exist and reference the copied
      // logo, so the asset is deliberately NOT released here.
      return const AssistantWriteAdapterResult(
        transactionStatus: AssistantWriteTransactionStatus.uncertain,
        idempotencyStatus: AssistantWriteIdempotencyStatus.firstExecution,
        executed: false,
        mutatedErp: false,
        failure: AssistantWriteFailure(
          code: AssistantWriteFailureCode.timeout,
          message:
              'Timeout ao criar rascunho — consulte idempotência antes de repetir',
          retryable: false,
          uncertain: true,
        ),
        summary: 'Resultado incerto por timeout',
      );
    } on Exception catch (error) {
      // The failure happened before the draft was confirmed as persisted.
      await _rollbackIssuerLogo(capturedIssuer);
      return AssistantWriteAdapterResult(
        transactionStatus: AssistantWriteTransactionStatus.failed,
        idempotencyStatus: AssistantWriteIdempotencyStatus.firstExecution,
        executed: false,
        mutatedErp: false,
        failure: AssistantWriteFailure(
          code: AssistantWriteFailureCode.serviceFailure,
          message: 'Erro no adapter: $error',
        ),
        summary: 'Falha no adapter de orçamento',
      );
    }
  }

  Quote _toQuoteDraft(
    AssistantWriteTransaction transaction,
    QuoteCompanySnapshot? companySnapshot,
  ) {
    final payload = transaction.payload;
    final quoteId = transaction.idempotencyKey.derivedDraftId;
    final timestamp = transaction.context.timestamp;
    final quantity = double.tryParse(payload.lineItemQuantity) ?? 1;
    final unitPrice = int.tryParse(payload.lineItemUnitPriceCents) ?? 0;
    final lineTotal = (quantity * unitPrice).round();
    final clientType = payload.clientType == 'company'
        ? QuoteClientType.company
        : QuoteClientType.individual;

    return Quote(
      id: quoteId,
      number: 'IGNORED',
      status: QuoteStatus.draft,
      clientSnapshot: QuoteClientSnapshot(
        type: clientType,
        displayName: payload.clientDisplayName.trim().isEmpty
            ? 'Cliente (assistente)'
            : payload.clientDisplayName.trim(),
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: payload.attributes['eventName'],
        type: payload.attributes['eventType'],
        guestCount: int.tryParse(payload.attributes['guestCount'] ?? ''),
      ),
      items: [
        QuoteLineItem(
          name: payload.lineItemName.trim().isEmpty
              ? 'Item (assistente)'
              : payload.lineItemName.trim(),
          unit: payload.lineItemUnit.trim().isEmpty
              ? 'un'
              : payload.lineItemUnit,
          quantity: quantity <= 0 ? 1 : quantity,
          unitPriceCents: unitPrice < 0 ? 0 : unitPrice,
          lineTotalCents: lineTotal < 0 ? 0 : lineTotal,
        ),
      ],
      subtotalCents: 0,
      discountCents: 0,
      freightCents: 0,
      totalCents: 0,
      statusHistory: const [],
      notes: payload.notes.isEmpty ? null : payload.notes,
      companySnapshot: companySnapshot,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  /// Freezes the issuer for this attempt.
  ///
  /// With no port configured there is nothing to freeze — the draft is created
  /// without an issuer and the caller gets the explicit
  /// [missingIssuerWarning]. A port that throws propagates and aborts the write.
  Future<QuoteNewDraftCompanySnapshotResult> _captureIssuer(
    String quoteId,
    DateTime timestamp,
  ) {
    final port = _companySnapshotPort;
    if (port == null) {
      return Future.value(const QuoteNewDraftCompanySnapshotResult());
    }
    return port.capture(quoteId: quoteId, timestamp: timestamp);
  }

  /// Releases the logo asset copied by this attempt, if any.
  ///
  /// [keep] is the reference the PERSISTED draft points to (if any): when the
  /// copy of this attempt landed on that same reference — a replay with the same
  /// quoteId and timestamp lands on the same file name — releasing it would
  /// delete the logo of the surviving draft, so it is deliberately preserved.
  Future<void> _rollbackIssuerLogo(
    QuoteNewDraftCompanySnapshotResult? captured, {
    String? keep,
  }) {
    final port = _companySnapshotPort;
    if (port == null || captured == null) {
      return Future.value();
    }
    if (keep != null && captured.copiedLogoReference == keep) {
      return Future.value();
    }
    return port.rollback(captured);
  }

  AssistantWriteFailure _unsupportedFailure(AssistantWritePayload payload) {
    if (payload.operation != AssistantWriteOperation.create) {
      return const AssistantWriteFailure(
        code: AssistantWriteFailureCode.unsupportedOperation,
        message: 'Somente create é suportado no adapter de orçamento',
      );
    }
    if (payload.target != AssistantWriteTarget.quote) {
      return const AssistantWriteFailure(
        code: AssistantWriteFailureCode.unsupportedTarget,
        message: 'Somente target quote é suportado',
      );
    }
    if (payload.requestedState != AssistantWriteEntityState.draft) {
      return const AssistantWriteFailure(
        code: AssistantWriteFailureCode.invalidDraftState,
        message: 'Somente estado Draft é suportado',
      );
    }
    return const AssistantWriteFailure(
      code: AssistantWriteFailureCode.validationDenied,
      message: 'Payload não suportado pelo QuoteAssistantWriteAdapter',
    );
  }
}
