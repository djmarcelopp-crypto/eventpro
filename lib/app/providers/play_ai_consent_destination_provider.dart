import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';

/// App composition root for PLAY AI consent destination (FEATURE-022).
///
/// Supplies only the closed local mock destination. Never remote, HTTP, SDK,
/// or API keys. PLAY widgets receive [PlayAiConsentDestination] via constructor
/// injection — assistant code must not invent a destination fallback.
final playAiConsentDestinationProvider = Provider<PlayAiConsentDestination>(
  (ref) => PlayAiConsentDestination.localMock(),
);
