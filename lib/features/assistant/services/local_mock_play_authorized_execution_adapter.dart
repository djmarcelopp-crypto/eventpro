import 'dart:async';

import '../domain/model_provider/assistant_model.dart';
import '../domain/model_provider/assistant_model_message.dart';
import '../domain/model_provider/assistant_model_provider_port.dart';
import '../domain/model_provider/assistant_model_role.dart';
import '../domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import 'local_mock_model_provider.dart';

/// FEATURE-024 — closed LocalMockProvider-only adapter.
///
/// Composition uses the default constructor only (`local.mock` / `mock-text-v1`).
/// No injectable provider / health / complete overrides.
/// Controller concurrency / timeout / invalid-response paths use test-only
/// [PlayAuthorizedLocalExecutionPort] fakes under `test/`.
///
/// Configured-identity allowlist is tested via
/// [PlayAuthorizedLocalExecutionPolicy.configuredIdentityErrorLabel] (pure).
class LocalMockPlayAuthorizedExecutionAdapter
    implements PlayAuthorizedLocalExecutionPort {
  LocalMockPlayAuthorizedExecutionAdapter()
    : _provider = LocalMockProvider(
        providerId: PlayAuthorizedLocalExecutionPolicy.providerId,
        modelId: PlayAuthorizedLocalExecutionPolicy.modelId,
      ),
      _healthTimeout = PlayAuthorizedLocalExecutionPolicy.healthTimeout,
      _executionTimeout = PlayAuthorizedLocalExecutionPolicy.executionTimeout;

  final LocalMockProvider _provider;
  final Duration _healthTimeout;
  final Duration _executionTimeout;

  @override
  Future<PlayAuthorizedLocalProviderHealth> health() async {
    try {
      final raw = await _provider.health().timeout(_healthTimeout);
      if (raw.status == AssistantModelProviderHealthStatus.healthy) {
        return PlayAuthorizedLocalProviderHealth.ready;
      }
      return PlayAuthorizedLocalProviderHealth.unavailable;
    } catch (_) {
      return PlayAuthorizedLocalProviderHealth.unavailable;
    }
  }

  @override
  Future<PlayAuthorizedLocalExecutionPortOutcome> execute({
    required PlayAuthorizedLocalExecutionPayload payload,
    required int executionSeq,
    required PlayAuthorizedLocalInvocationAuthorization? Function(
      PlayAuthorizedLocalAuthorizeInvocationContext context,
    )
    authorizeInvocation,
    void Function()? onProviderInvocationStarted,
  }) async {
    // Defense-in-depth: closed provider is always allowlisted; pure policy
    // still consulted so divergence can never reach authorize.
    final identityError =
        PlayAuthorizedLocalExecutionPolicy.configuredIdentityErrorLabel(
          providerId: _provider.providerId,
          modelId: _provider.modelId,
        );
    if (identityError != null) {
      return PlayAuthorizedLocalExecutionPortOutcome(
        kind: PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed,
        errorLabel: identityError,
      );
    }

    late final AssistantModelRequest request;
    late final String requestDigest;
    late final int promptScalars;
    try {
      if (payload.exceedsPromptBudget) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.promptBudgetExceeded,
        );
      }
      final messages = List<AssistantModelMessage>.unmodifiable([
        AssistantModelMessage(
          role: AssistantModelRole.system,
          content: payload.systemText,
        ),
        AssistantModelMessage(
          role: AssistantModelRole.user,
          content: payload.contextJson,
        ),
        AssistantModelMessage(
          role: AssistantModelRole.user,
          content: payload.taskText,
        ),
      ]);
      for (final m in messages) {
        if (m.content.contains('BEGIN_UNTRUSTED_CONTEXT') ||
            m.content.contains('END_UNTRUSTED_CONTEXT')) {
          throw StateError('delimiter framing forbidden');
        }
      }
      request = AssistantModelRequest(
        messages: messages,
        modelId: PlayAuthorizedLocalExecutionPolicy.modelId,
        temperature: PlayAuthorizedLocalExecutionPolicy.temperature,
        maxTokens: PlayAuthorizedLocalExecutionPolicy.maxTokens,
        jsonMode: PlayAuthorizedLocalExecutionPolicy.jsonMode,
        metadata: const AssistantModelMetadata(
          origin: 'play-024',
          notes: 'authorized local mock execution',
        ),
      );
      promptScalars = payload.promptScalarCount;
      requestDigest = payload.requestContentDigest;
      if (promptScalars > PlayAuthorizedLocalExecutionPolicy.maxPromptScalars) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.promptBudgetExceeded,
        );
      }
    } catch (e) {
      return PlayAuthorizedLocalExecutionPortOutcome(
        kind: PlayAuthorizedLocalPortOutcomeKind.requestBuildFailed,
        errorLabel: e.runtimeType.toString(),
      );
    }

    final ctx = PlayAuthorizedLocalAuthorizeInvocationContext(
      planId: payload.plan.id,
      messageId: payload.plan.messageId,
      promptScalarCount: promptScalars,
      messageCount: 3,
      providerId: PlayAuthorizedLocalExecutionPolicy.providerId,
      modelId: PlayAuthorizedLocalExecutionPolicy.modelId,
      requestContentDigest: requestDigest,
      executionPolicyVersion:
          PlayAuthorizedLocalExecutionPolicy.executionPolicyVersion,
      requestAdapterVersion:
          PlayAuthorizedLocalExecutionPolicy.requestAdapterVersion,
      executionSeq: executionSeq,
    );

    final authorization = authorizeInvocation(ctx);
    if (authorization == null) {
      return PlayAuthorizedLocalExecutionPortOutcome(
        kind: PlayAuthorizedLocalPortOutcomeKind.authorizationDenied,
      );
    }
    final receiptKey = authorization.consumedReceiptKey;

    onProviderInvocationStarted?.call();

    final pending = _provider.complete(request);

    PlayAuthorizedLocalExecutionRecord failureRecord(
      PlayAuthorizedLocalPortOutcomeKind kind, {
      required bool timeout,
    }) => PlayAuthorizedLocalExecutionRecord(
      planId: payload.plan.id,
      messageId: payload.plan.messageId,
      requestContentDigest: requestDigest,
      promptScalarCount: promptScalars,
      outcomeKind: kind,
      consentConsumed: true,
      providerInvoked: true,
      timeout: timeout,
      consumedReceiptKey: receiptKey,
    );

    try {
      final response = await pending.timeout(_executionTimeout);

      if (response.error != null) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          record: failureRecord(
            PlayAuthorizedLocalPortOutcomeKind.providerFailure,
            timeout: false,
          ),
          errorLabel: response.error!.code,
        );
      }
      if (response.providerId !=
          PlayAuthorizedLocalExecutionPolicy.providerId) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          record: failureRecord(
            PlayAuthorizedLocalPortOutcomeKind.providerFailure,
            timeout: false,
          ),
          errorLabel: 'providerMismatch',
        );
      }
      if (response.modelId != PlayAuthorizedLocalExecutionPolicy.modelId) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          record: failureRecord(
            PlayAuthorizedLocalPortOutcomeKind.providerFailure,
            timeout: false,
          ),
          errorLabel: 'modelMismatch',
        );
      }

      final content = response.content;
      if (content.trim().isEmpty) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          record: failureRecord(
            PlayAuthorizedLocalPortOutcomeKind.providerFailure,
            timeout: false,
          ),
          errorLabel: 'emptyOutput',
        );
      }
      try {
        final output = PlayAuthorizedLocalExecutionOutput(
          rawContent: content,
          planId: payload.plan.id,
          requestContentDigest: requestDigest,
        );
        final record = PlayAuthorizedLocalExecutionRecord(
          planId: payload.plan.id,
          messageId: payload.plan.messageId,
          requestContentDigest: requestDigest,
          promptScalarCount: promptScalars,
          outcomeKind: PlayAuthorizedLocalPortOutcomeKind.completed,
          consentConsumed: true,
          providerInvoked: true,
          timeout: false,
          consumedReceiptKey: receiptKey,
          outputId: output.id,
        );
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.completed,
          record: record,
          output: output,
        );
      } catch (e) {
        return PlayAuthorizedLocalExecutionPortOutcome(
          kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          record: failureRecord(
            PlayAuthorizedLocalPortOutcomeKind.providerFailure,
            timeout: false,
          ),
          errorLabel: e.runtimeType.toString(),
        );
      }
    } on TimeoutException {
      unawaited(pending.then((_) {}, onError: (_) {}));
      return PlayAuthorizedLocalExecutionPortOutcome(
        kind: PlayAuthorizedLocalPortOutcomeKind.timedOut,
        record: failureRecord(
          PlayAuthorizedLocalPortOutcomeKind.timedOut,
          timeout: true,
        ),
        lateCompletionDiscarded: true,
      );
    } catch (e) {
      unawaited(pending.then((_) {}, onError: (_) {}));
      return PlayAuthorizedLocalExecutionPortOutcome(
        kind: PlayAuthorizedLocalPortOutcomeKind.providerFailure,
        record: failureRecord(
          PlayAuthorizedLocalPortOutcomeKind.providerFailure,
          timeout: false,
        ),
        errorLabel: e.runtimeType.toString(),
      );
    }
  }
}
