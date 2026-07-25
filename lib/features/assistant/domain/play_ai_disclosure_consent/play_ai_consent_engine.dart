import 'play_ai_consent_destination.dart';
import 'play_ai_consent_input.dart';
import 'play_ai_consent_pack_projection.dart';
import 'play_ai_consent_policy.dart';
import 'play_ai_consent_receipt.dart';
import 'play_ai_consent_types.dart';
import 'play_ai_disclosure.dart';

/// FEATURE-022 — pure prepare / receipt builders (no receipt store).
class LocalPlayAiConsentEngine {
  const LocalPlayAiConsentEngine();

  /// Prepare outcome without observation (facade wraps metrics).
  PlayAiConsentEnginePrepare prepare(PlayAiConsentPrepareInput input) {
    final projection = input.projection;
    if (projection == null) {
      return const PlayAiConsentEnginePrepare(
        status: PlayAiConsentStatus.packUnavailable,
      );
    }

    if (projection.playMessageId != input.playMessageId) {
      return const PlayAiConsentEnginePrepare(
        status: PlayAiConsentStatus.prerequisitesUnavailable,
      );
    }

    final inCorr = input.correlationId;
    final projCorr = projection.correlationId;
    if (inCorr != null &&
        inCorr.isNotEmpty &&
        projCorr != null &&
        projCorr.isNotEmpty &&
        inCorr != projCorr) {
      return const PlayAiConsentEnginePrepare(
        status: PlayAiConsentStatus.prerequisitesUnavailable,
      );
    }

    if (!projection.projectedPackStatus.isUsable ||
        projection.empty ||
        projection.packId.isEmpty) {
      return const PlayAiConsentEnginePrepare(
        status: PlayAiConsentStatus.packUnavailable,
      );
    }

    final destination = input.destination;
    if (destination == null) {
      return const PlayAiConsentEnginePrepare(
        status: PlayAiConsentStatus.destinationRequired,
      );
    }

    if (!destination.isEligible) {
      return PlayAiConsentEnginePrepare(
        status: PlayAiConsentStatus.destinationIneligible,
        disclosure: PlayAiDisclosure(
          projection: projection,
          destination: destination,
        ),
      );
    }

    final disclosure = PlayAiDisclosure(
      projection: projection,
      destination: destination,
    );
    return PlayAiConsentEnginePrepare(
      status: PlayAiConsentStatus.disclosureReady,
      disclosure: disclosure,
    );
  }

  PlayAiConsentReceipt buildReceipt({
    required String messageId,
    required String? correlationId,
    required PlayAiDisclosure disclosure,
    required int consentGeneration,
    required PlayAiConsentDecision decision,
  }) {
    return PlayAiConsentReceipt(
      messageId: messageId,
      correlationId: correlationId ?? disclosure.correlationId,
      packId: disclosure.packId,
      disclosureId: disclosure.id,
      destinationId: disclosure.destinationId,
      budgetVersion: disclosure.budgetVersion,
      consentGeneration: consentGeneration,
      decision: decision,
    );
  }

  /// Active grant validity against current conversation context.
  bool isActiveGrantValid({
    required PlayAiConsentReceipt receipt,
    required int currentGeneration,
    required String currentMessageId,
    required String currentPackId,
    required String currentDisclosureId,
    required String currentDestinationId,
    required int currentBudgetVersion,
  }) {
    return receipt.decision == PlayAiConsentDecision.grantedOnce &&
        receipt.remainingUses == 1 &&
        receipt.consentGeneration == currentGeneration &&
        receipt.messageId == currentMessageId &&
        receipt.packId == currentPackId &&
        receipt.disclosureId == currentDisclosureId &&
        receipt.destinationId == currentDestinationId &&
        receipt.policyVersion == PlayAiConsentPolicy.policyVersion &&
        receipt.budgetVersion == currentBudgetVersion;
  }

  /// FEATURE-024 — consumed receipts never validate as active grants.
  bool isConsumedReceipt(PlayAiConsentReceipt receipt) => receipt.isConsumed;

  bool isDestinationEligible(PlayAiConsentDestination destination) =>
      destination.isEligible;

  static bool projectionContainsNeedle(
    PlayAiConsentPackProjection projection,
    String needle,
  ) {
    final encoded = projection.toDeterministicMap().toString();
    return encoded.contains(needle);
  }
}

class PlayAiConsentEnginePrepare {
  const PlayAiConsentEnginePrepare({required this.status, this.disclosure});

  final PlayAiConsentStatus status;
  final PlayAiDisclosure? disclosure;
}
