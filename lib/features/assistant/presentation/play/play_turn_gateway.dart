import '../../domain/context_memory/context_memory.dart';
import '../../domain/operational_memory/operational_memory.dart';
import '../../models/assistant_confidence.dart';
import '../../models/assistant_input_origin.dart';
import '../../models/assistant_intent.dart';
import '../../models/assistant_intent_type.dart';
import '../../models/assistant_parse_result.dart';
import '../../models/assistant_request.dart';
import '../../services/assistant_capabilities.dart';
import '../../services/local_assistant_intent_classifier.dart';
import '../../utils/assistant_text_normalizer.dart';

/// CP-P2 — decision of the routing/security head of a turn.
///
/// Every field is the *exact* value the pipeline computed inline before the
/// extraction: [turnText] is the (possibly rewritten) text the rest of the
/// pipeline must use, [primary] is the classified intent, [isReadQuote] the
/// quote shortcut flag and [resetOperationalMemory] the flag consumed much
/// later by the operational memory recording.
class PlayTurnGatewayDecision {
  const PlayTurnGatewayDecision({
    required this.turnText,
    required this.primary,
    required this.isReadQuote,
    required this.resetOperationalMemory,
    this.blockedReplyText,
  });

  /// Non-null when a security gate refused the turn. The pipeline answers with
  /// this text immediately instead of continuing — the same early return as
  /// before. [isReadQuote] stays false on this path because it is computed
  /// after the gates, exactly where it was before.
  final String? blockedReplyText;

  final String turnText;
  final AssistantIntent primary;
  final bool isReadQuote;
  final bool resetOperationalMemory;

  bool get isBlocked => blockedReplyText != null;
}

/// CP-P2 — normalization, classification and security gates of one PLAY turn.
///
/// This is a **verbatim move** of the block that used to live inline in
/// `PlayLocalPipeline.process`. Nothing was rewritten: the gate order, the
/// switch arms, the replies, the capability check and the classification are
/// the original code with `_field` renamed to `field`. The pipeline already
/// called the Agenda action gate before this block and continues to do so — the
/// gateway runs after it, in the same position as before.
///
/// Deliberately excluded:
/// * the Agenda **mutation** gate (`_handleAgendaActionTurn`), still owned by
///   `PlayLocalPipeline` and scheduled for the agenda-action checkpoint — it
///   would force a circular import of `PlayPipelineResult` and a callback back
///   into the pipeline;
/// * the FEATURE-024/025 follow-up resolution, which runs after [resolve].
///
/// The gateway never builds a `PlayPipelineResult` and never touches the
/// conversation transcript: it only *decides*, so the result assembly stays in
/// the pipeline.
class PlayTurnGateway {
  const PlayTurnGateway({
    required this.capabilities,
    required this.operationalMemory,
    required this.contextMemory,
    required this.classifier,
  });

  final AssistantCapabilities capabilities;
  final LocalOperationalConversationMemory operationalMemory;
  final LocalContextMemoryFacade contextMemory;
  final LocalAssistantIntentClassifier classifier;

  PlayTurnGatewayDecision resolve({
    required String rawText,
    required String correlationId,
    required DateTime now,
  }) {
    // C5.10 — deterministic operational continuation resolution. Short user
    // turns ("autorizado", "sim", "não", "e amanhã?", "qual o status dele?")
    // are resolved against the previous turn state. When a continuation
    // rewrites the text, the pipeline processes the rewritten turn instead of
    // the raw one. Never uses the LLM to decide this.
    var turnText = rawText;
    String? deniedReply;
    var resetOperationalMemory = false;
    if (capabilities.canPlayOperationalConversationMemory) {
      final continuation = operationalMemory.detectContinuation(rawText);
      switch (continuation.kind) {
        case OperationalContinuationKind.authorizationGranted:
          turnText = continuation.rewrittenText ?? rawText;
          operationalMemory.clearPending();
        case OperationalContinuationKind.authorizationDenied:
        case OperationalContinuationKind.confirmationDenied:
          operationalMemory.clearPending();
          deniedReply = 'Entendido. Não vou executar essa consulta.';
        case OperationalContinuationKind.temporalShift:
        case OperationalContinuationKind.entityContinuation:
          turnText = continuation.rewrittenText ?? rawText;
        case OperationalContinuationKind.explicitCorrection:
          resetOperationalMemory = true;
          contextMemory.clearSession(tool: 'play.correction');
          operationalMemory.clear();
        case OperationalContinuationKind.confirmationAffirmed:
        case OperationalContinuationKind.ambiguousReference:
        case OperationalContinuationKind.none:
          break;
      }
    }

    final request = AssistantRequest(
      id: correlationId,
      rawText: turnText,
      locale: 'pt_BR',
      timezone: 'America/Campo_Grande',
      timestamp: now,
      origin: AssistantInputOrigin.typedText,
    );
    final parse = AssistantParseResult(
      entities: const [],
      normalizedText: turnText,
    );
    final intents = classifier.classify(request: request, parseResult: parse);
    final primary = intents.isNotEmpty
        ? intents.first
        : const AssistantIntent(
            type: AssistantIntentType.unknown,
            confidence: AssistantConfidence.none,
          );

    if (deniedReply != null) {
      return PlayTurnGatewayDecision(
        turnText: turnText,
        primary: primary,
        isReadQuote: false,
        resetOperationalMemory: resetOperationalMemory,
        blockedReplyText: deniedReply,
      );
    }

    // C5.11 — equipment/stock WRITE requests never execute and never pretend
    // to. This checkpoint has only the structured read path: a deterministic
    // natural reply explains the action is not available. No ERP write, no
    // authorization pendency, no LLM round-trip (the model could invent an
    // execution).
    if (LocalAssistantIntentClassifier.isExplicitEquipmentWrite(
      AssistantTextNormalizer.fold(turnText),
    )) {
      return PlayTurnGatewayDecision(
        turnText: turnText,
        primary: primary,
        isReadQuote: false,
        resetOperationalMemory: resetOperationalMemory,
        blockedReplyText:
            'Ainda não consigo alterar o estoque de equipamentos. '
            'Posso consultar status, manutenção, disponibilidade e quantidade, '
            'mas registrar manutenção, dar baixa ou reservar equipamentos ainda '
            'não está disponível nesta versão.',
      );
    }

    final isReadQuote = primary.type == AssistantIntentType.readQuote;

    return PlayTurnGatewayDecision(
      turnText: turnText,
      primary: primary,
      isReadQuote: isReadQuote,
      resetOperationalMemory: resetOperationalMemory,
    );
  }
}
