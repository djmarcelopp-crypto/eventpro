import 'dart:convert';

import 'play_authorized_local_execution_envelope_projection.dart';
import 'play_authorized_local_execution_plan.dart';
import 'play_authorized_local_execution_policy.dart';
import 'play_authorized_local_execution_stable_digest.dart';

/// FEATURE-024 — immutable execution payload (plan + projected envelope).
class PlayAuthorizedLocalExecutionPayload {
  factory PlayAuthorizedLocalExecutionPayload({
    required PlayAuthorizedLocalExecutionPlan plan,
    required PlayAuthorizedLocalExecutionEnvelopeProjection envelope,
  }) {
    if (plan.envelopeId != envelope.envelopeId) {
      throw ArgumentError('plan/envelope id mismatch');
    }
    if (plan.leaseId != envelope.leaseId) {
      throw ArgumentError('plan/lease id mismatch');
    }
    final systemText = envelope.trustedInstructionText;
    final contextJson = buildUntrustedContextJson(envelope);
    final taskText = PlayAuthorizedLocalExecutionPolicy.taskText;
    final systemDigest = playAuthorizedLocalContentDigest(systemText);
    final contextDigest = playAuthorizedLocalContentDigest(contextJson);
    final taskDigest = playAuthorizedLocalContentDigest(taskText);
    final promptScalars =
        systemText.runes.length +
        contextJson.runes.length +
        taskText.runes.length;
    final requestDigest = playAuthorizedLocalRequestContentDigest(
      messageCount: 3,
      promptScalarCount: promptScalars,
      systemDigest: systemDigest,
      contextJsonDigest: contextDigest,
      taskDigest: taskDigest,
      modelId: plan.modelId,
    );
    return PlayAuthorizedLocalExecutionPayload._(
      plan: plan,
      envelope: envelope,
      systemText: systemText,
      contextJson: contextJson,
      taskText: taskText,
      promptScalarCount: promptScalars,
      systemDigest: systemDigest,
      contextJsonDigest: contextDigest,
      taskDigest: taskDigest,
      requestContentDigest: requestDigest,
    );
  }

  const PlayAuthorizedLocalExecutionPayload._({
    required this.plan,
    required this.envelope,
    required this.systemText,
    required this.contextJson,
    required this.taskText,
    required this.promptScalarCount,
    required this.systemDigest,
    required this.contextJsonDigest,
    required this.taskDigest,
    required this.requestContentDigest,
  });

  final PlayAuthorizedLocalExecutionPlan plan;
  final PlayAuthorizedLocalExecutionEnvelopeProjection envelope;
  final String systemText;
  final String contextJson;
  final String taskText;
  final int promptScalarCount;
  final String systemDigest;
  final String contextJsonDigest;
  final String taskDigest;
  final String requestContentDigest;

  bool get exceedsPromptBudget =>
      promptScalarCount > PlayAuthorizedLocalExecutionPolicy.maxPromptScalars;

  Map<String, Object?> toDeterministicMap() => {
    'plan': plan.toDeterministicMap(),
    'envelope': envelope.toDeterministicMap(),
    'promptScalarCount': promptScalarCount,
    'systemDigest': systemDigest,
    'contextJsonDigest': contextJsonDigest,
    'taskDigest': taskDigest,
    'requestContentDigest': requestContentDigest,
    'messageCount': 3,
    'exceedsPromptBudget': exceedsPromptBudget,
    // prompt texts omitted
  };

  /// Canonical JSON for untrusted context (schema + ordered entries).
  static String buildUntrustedContextJson(
    PlayAuthorizedLocalExecutionEnvelopeProjection envelope,
  ) {
    final entries = <Map<String, Object?>>[];
    for (final e in envelope.entries) {
      entries.add({
        'i': e.index,
        'kind': e.kind.name,
        'support': e.support.name,
        'truncated': e.truncated,
        'contentDigest': e.contentDigest,
        'scalarCount': e.scalarCount,
        'text': e.text,
      });
    }
    final root = <String, Object?>{
      'schema': PlayAuthorizedLocalExecutionPolicy.untrustedContextSchema,
      'entryCount': entries.length,
      'entries': entries,
    };
    return jsonEncode(root);
  }
}
